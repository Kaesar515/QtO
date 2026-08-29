import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/platform/android_managed_model_download_bridge.dart';
import 'package:mind_flow/ui/components/metered_model_download_confirmation.dart';

class _NetworkBridge extends AndroidManagedModelDownloadBridge {
  _NetworkBridge(this.metered) : super(supportsPlatformOverride: true);

  final bool metered;

  @override
  Future<bool> isActiveNetworkMetered() async => metered;
}

class _FailingNetworkBridge extends AndroidManagedModelDownloadBridge {
  _FailingNetworkBridge() : super(supportsPlatformOverride: true);

  @override
  Future<bool> isActiveNetworkMetered() =>
      Future<bool>.error(StateError('network state unavailable'));
}

void main() {
  Future<void> pumpLauncher(
    WidgetTester tester, {
    required bool metered,
    required ValueChanged<ManagedModelDownloadNetworkDecision> onDecision,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                onDecision(
                  await confirmManagedModelDownloadNetwork(
                    context,
                    bridge: _NetworkBridge(metered),
                    modelDisplayName: 'QtO Pro AI',
                    expectedSizeBytes: 2588147712,
                  ),
                );
              },
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('unmetered download proceeds without a confirmation dialog',
      (tester) async {
    ManagedModelDownloadNetworkDecision? decision;
    await pumpLauncher(
      tester,
      metered: false,
      onDecision: (value) => decision = value,
    );

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('Use mobile data?'), findsNothing);
    expect(decision?.proceed, isTrue);
    expect(decision?.allowMetered, isFalse);
  });

  testWidgets('metered download shows size and cancel keeps it blocked',
      (tester) async {
    ManagedModelDownloadNetworkDecision? decision;
    await pumpLauncher(
      tester,
      metered: true,
      onDecision: (value) => decision = value,
    );

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('Use mobile data?'), findsOneWidget);
    expect(find.textContaining('QtO Pro AI needs 2.59 GB'), findsOneWidget);
    expect(find.textContaining('roaming remain blocked'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(decision?.proceed, isFalse);
    expect(decision?.allowMetered, isFalse);
  });

  testWidgets('metered confirmation allows only the requested download',
      (tester) async {
    ManagedModelDownloadNetworkDecision? decision;
    await pumpLauncher(
      tester,
      metered: true,
      onDecision: (value) => decision = value,
    );

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use mobile data'));
    await tester.pumpAndSettle();

    expect(decision?.proceed, isTrue);
    expect(decision?.allowMetered, isTrue);
  });

  testWidgets('network query failure asks instead of silently blocking',
      (tester) async {
    ManagedModelDownloadNetworkDecision? decision;
    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                decision = await confirmManagedModelDownloadNetwork(
                  context,
                  bridge: _FailingNetworkBridge(),
                  modelDisplayName: 'QtO Pro AI',
                  expectedSizeBytes: 2588147712,
                );
              },
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('Use mobile data?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(decision?.proceed, isFalse);
  });
}
