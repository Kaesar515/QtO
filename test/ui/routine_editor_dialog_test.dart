import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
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
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() async {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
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
  });
}
