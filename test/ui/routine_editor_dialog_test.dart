import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/routine_editor_dialog.dart';

import '../helpers/widget_test_harness.dart';

void main() {
  group('RoutineEditorDialog', () {
    late AppDatabase db;
    late RoutinesRepository routinesRepository;
    var cleanupRegistered = false;
    var cleanedUp = false;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      routinesRepository = RoutinesRepository(db);
      cleanupRegistered = false;
      cleanedUp = false;
    });

    Future<void> cleanupDialog(WidgetTester tester) async {
      if (cleanedUp) return;
      cleanedUp = true;
      await cleanupWidgetTest(tester, dispose: db.close);
    }

    Future<void> pumpDialog(
      WidgetTester tester, {
      RoutineEditorDialog dialog = const RoutineEditorDialog(),
      Size size = const Size(800, 1280),
      Locale? locale,
      FakeViewPadding viewInsets = FakeViewPadding.zero,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = viewInsets;
      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() async {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewInsets();
          await cleanupDialog(tester);
        });
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            routinesRepositoryProvider.overrideWithValue(routinesRepository),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: Center(child: dialog),
            ),
          ),
        ),
      );
      await pumpTestFrames(tester);
    }

    testWidgets('uses paired columns on large tablets', (tester) async {
      await pumpDialog(
        tester,
        size: const Size(1366, 1024),
      );

      final schedule = tester.getTopLeft(find.text('Schedule'));
      final routineTime = tester.getTopLeft(find.text('Routine time'));

      expect((schedule.dy - routineTime.dy).abs(), lessThan(24));
      expect(routineTime.dx, greaterThan(schedule.dx + 220));

      await cleanupDialog(tester);
    });

    testWidgets('localizes routine creation copy in German', (tester) async {
      await pumpDialog(
        tester,
        locale: const Locale('de'),
      );

      expect(find.text('Neue Routine'), findsOneWidget);
      expect(find.text('Zeitplan'), findsOneWidget);
      expect(find.text('Täglich'), findsOneWidget);
      expect(find.text('Werktage'), findsOneWidget);
      expect(find.text('Routinezeit'), findsOneWidget);
      expect(find.text('Zeit festlegen'), findsNWidgets(2));
      expect(find.text('What routine do you want to track?'), findsNothing);
      expect(find.text('Schedule'), findsNothing);

      await cleanupDialog(tester);
    });

    testWidgets('focuses the title field when creating a new routine',
        (tester) async {
      await pumpDialog(tester);

      expect(
        find.byWidgetPredicate(
          (widget) => widget is EditableText && widget.focusNode.hasFocus,
        ),
        findsOneWidget,
      );

      await cleanupDialog(tester);
    });

    testWidgets('keeps the routine editor body visible with the keyboard open',
        (tester) async {
      await pumpDialog(
        tester,
        size: const Size(412, 915),
      );
      final baselineTop = tester.getTopLeft(find.text('New Routine')).dy;

      await pumpDialog(
        tester,
        size: const Size(412, 915),
        viewInsets: const FakeViewPadding(bottom: 296),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('What routine do you want to track?'), findsOneWidget);
      expect(find.text('Details (optional)'), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);
      expect(
        (tester.getTopLeft(find.text('New Routine')).dy - baselineTop).abs(),
        lessThan(120),
      );

      await cleanupDialog(tester);
    });
  });
}
