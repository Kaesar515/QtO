import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/data_export_dialog.dart';

import '../helpers/overflow_test_guard.dart';

class _DialogLauncher extends StatefulWidget {
  const _DialogLauncher();

  @override
  State<_DialogLauncher> createState() => _DialogLauncherState();
}

class _DialogLauncherState extends State<_DialogLauncher> {
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    if (!_opened) {
      _opened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        showDialog<void>(
          context: context,
          builder: (_) => const DataExportDialog(),
        );
      });
    }
    return const Scaffold(body: SizedBox.shrink());
  }
}

void main() {
  testWidgets('data export dialog uses side-by-side action cards on tablets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const _DialogLauncher(),
      ),
    );
    await tester.pumpAndSettle();

    final backups = tester.getTopLeft(find.text('Local Backups'));
    final imports = tester.getTopLeft(find.text('Import Notes'));

    expect((backups.dy - imports.dy).abs(), lessThan(24));
    expect(imports.dx, greaterThan(backups.dx + 220));
  });

  testWidgets(
    'data export dialog survives compact German width with larger text',
    (tester) async {
      final collector = FlutterErrorCollector()..start();
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: const TextScaler.linear(1.6),
              ),
              child: child!,
            );
          },
          home: const _DialogLauncher(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DataExportDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      collector.expectNoOverflow();
      collector.stop();
    },
  );
}
