import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_header_metric_badge.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/screens/routine_screen.dart';

import '../helpers/widget_test_harness.dart';

void main() {
  group('RoutineScreen compact cards', () {
    late List<RoutineItem> routines;
    var cleanupRegistered = false;
    var cleanedUp = false;

    setUp(() {
      routines = const <RoutineItem>[];
      cleanupRegistered = false;
      cleanedUp = false;
    });

    Future<void> cleanupRoutineScreen(WidgetTester tester) async {
      if (cleanedUp) return;
      cleanedUp = true;
      await cleanupWidgetTest(tester);
    }

    Future<void> pumpRoutineScreen(
      WidgetTester tester, {
      Locale? locale,
    }) async {
      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() => cleanupRoutineScreen(tester));
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeRoutinesProvider.overrideWith(
              (ref) => Stream.value(routines),
            ),
            archivedRoutinesProvider.overrideWith(
              (ref) => Stream.value(const <RoutineItem>[]),
            ),
            selectedRoutineLogsProvider.overrideWith(
              (ref) => Stream.value(const <RoutineLog>[]),
            ),
          ],
          child: MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.darkTheme,
            home: const RoutineScreen(),
          ),
        ),
      );
      await pumpTestFrames(tester);
    }

    testWidgets('routine cards stay compact and show drag handles',
        (tester) async {
      const routineId = 1;
      routines = <RoutineItem>[
        RoutineItem(
          id: routineId,
          title: 'Morning stretch',
          details: 'Keep this hidden from compact card',
          repeatPattern: 'daily',
          createdAt: DateTime(2026, 4, 15, 12),
          manualOrder: 0,
          archived: false,
        ),
      ];

      await pumpRoutineScreen(tester);

      expect(find.text('Morning stretch'), findsOneWidget);
      expect(find.textContaining('streak'), findsNothing);
      expect(find.textContaining('in 7d'), findsNothing);
      expect(find.text('Due today'), findsNothing);
      expect(find.text('Not completed yet'), findsNothing);
      expect(
        find.byKey(const ValueKey('routine-drag-handle-1')),
        findsOneWidget,
      );

      await cleanupRoutineScreen(tester);
    });

    testWidgets('routine header exposes a sort control', (tester) async {
      await pumpRoutineScreen(tester);

      expect(find.byIcon(Icons.sort_rounded), findsOneWidget);

      await cleanupRoutineScreen(tester);
    });

    testWidgets('routine sort menu can order routines by scheduled time',
        (tester) async {
      routines = <RoutineItem>[
        RoutineItem(
          id: 1,
          title: 'Late stretch',
          details: null,
          repeatPattern: 'daily',
          repeatDaysCsv: null,
          scheduledMinutes: 11 * 60,
          reminderMinutes: null,
          createdAt: DateTime(2026, 4, 15, 12),
          manualOrder: 0,
          archived: false,
        ),
        RoutineItem(
          id: 2,
          title: 'Early journal',
          details: null,
          repeatPattern: 'daily',
          repeatDaysCsv: null,
          scheduledMinutes: 8 * 60,
          reminderMinutes: null,
          createdAt: DateTime(2026, 4, 15, 12),
          manualOrder: 1,
          archived: false,
        ),
      ];

      await pumpRoutineScreen(tester);

      expect(
        tester.getTopLeft(find.text('Late stretch')).dy,
        lessThan(tester.getTopLeft(find.text('Early journal')).dy),
      );

      await tester.tap(find.byIcon(Icons.sort_rounded));
      await pumpTestFrames(tester);
      await tester.tap(find.text('Time'));
      await pumpTestFrames(tester);

      expect(
        tester.getTopLeft(find.text('Early journal')).dy,
        lessThan(tester.getTopLeft(find.text('Late stretch')).dy),
      );

      await cleanupRoutineScreen(tester);
    });

    testWidgets('routine header menu icon uses the shared notes sizing',
        (tester) async {
      await pumpRoutineScreen(tester);

      final menuButton = tester
          .widgetList<AppIconActionButton>(find.byType(AppIconActionButton))
          .firstWhere((widget) => widget.icon == Icons.menu_rounded);

      expect(menuButton.size, 44);
      expect(menuButton.iconSize, 24);

      await cleanupRoutineScreen(tester);
    });

    testWidgets(
        'routine header uses inline count text instead of the pill badge',
        (tester) async {
      await pumpRoutineScreen(tester);

      expect(find.text('0/0'), findsOneWidget);
      expect(find.byType(AppHeaderMetricBadge), findsNothing);

      final titleRect = tester.getRect(find.text('Routine'));
      final countRect = tester.getRect(find.text('0/0'));
      final countText = tester.widget<Text>(find.text('0/0'));
      final countContext = tester.element(find.text('0/0'));

      expect((countRect.center.dy - titleRect.center.dy).abs(), lessThan(18));
      expect(countRect.left, greaterThan(titleRect.right - 8));
      expect(
        countText.style?.color,
        isNot(Theme.of(countContext).colorScheme.onSurface),
      );
      expect((countRect.bottom - titleRect.bottom).abs(), lessThan(8));
      expect(countText.style?.fontSize, lessThan(16));
      expect(countText.style?.fontWeight, FontWeight.w500);

      await cleanupRoutineScreen(tester);
    });

    testWidgets(
        'switching routine days does not flash a central loading spinner',
        (tester) async {
      await pumpRoutineScreen(tester);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);

      await cleanupRoutineScreen(tester);
    });

    testWidgets(
        'completed routines fall below unfinished routines after toggle',
        (tester) async {
      final selectedDate = DateTime(2026, 5, 12);
      routines = <RoutineItem>[
        RoutineItem(
          id: 1,
          title: 'Morning stretch',
          details: null,
          repeatPattern: 'daily',
          createdAt: DateTime(2026, 4, 15, 12),
          manualOrder: 0,
          archived: false,
        ),
        RoutineItem(
          id: 2,
          title: 'Read book',
          details: null,
          repeatPattern: 'daily',
          createdAt: DateTime(2026, 4, 15, 12),
          manualOrder: 1,
          archived: false,
        ),
      ];
      final logs = <RoutineLog>[
        RoutineLog(
          id: 1,
          routineItemId: 1,
          dayKey: '2026-05-12',
          completed: true,
          completedAt: selectedDate,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeRoutinesProvider.overrideWith(
              (ref) => Stream.value(routines),
            ),
            archivedRoutinesProvider.overrideWith(
              (ref) => Stream.value(const <RoutineItem>[]),
            ),
            selectedRoutineLogsProvider.overrideWith(
              (ref) => Stream.value(logs),
            ),
            selectedRoutineDateProvider.overrideWith(
              (ref) => selectedDate,
            ),
          ],
          child: MaterialApp(
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.darkTheme,
            home: const RoutineScreen(),
          ),
        ),
      );
      await pumpTestFrames(tester);

      expect(
        tester.getTopLeft(find.text('Read book')).dy,
        lessThan(tester.getTopLeft(find.text('Morning stretch')).dy),
      );

      await cleanupRoutineScreen(tester);
    });

    testWidgets('arabic locale localizes routine actions menu', (tester) async {
      const routineId = 1;
      routines = <RoutineItem>[
        RoutineItem(
          id: routineId,
          title: 'Morning stretch',
          details: null,
          repeatPattern: 'daily',
          createdAt: DateTime(2026, 4, 15, 12),
          manualOrder: 0,
          archived: false,
        ),
      ];

      await pumpRoutineScreen(tester, locale: const Locale('ar'));

      await tester.longPress(find.text('Morning stretch'));
      await pumpTestFrames(tester);

      expect(find.text('تعديل الروتين'), findsOneWidget);
      expect(find.text('أرشفة الروتين'), findsOneWidget);
      expect(find.text('حذف الروتين'), findsOneWidget);
      expect(find.text('Edit routine'), findsNothing);

      await cleanupRoutineScreen(tester);
    });

    testWidgets('routine delete shows undo and restores from trash',
        (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final repository = RoutinesRepository(db);
      final routineId = await repository.addRoutine(title: 'Morning stretch');
      final routine = await repository.getRoutineById(routineId);
      routines = <RoutineItem>[routine!];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            routinesRepositoryProvider.overrideWithValue(repository),
            activeRoutinesProvider.overrideWith(
              (ref) => Stream.value(routines),
            ),
            archivedRoutinesProvider.overrideWith(
              (ref) => Stream.value(const <RoutineItem>[]),
            ),
            selectedRoutineLogsProvider.overrideWith(
              (ref) => Stream.value(const <RoutineLog>[]),
            ),
          ],
          child: MaterialApp(
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.darkTheme,
            home: const RoutineScreen(),
          ),
        ),
      );
      await pumpTestFrames(tester);

      await tester.longPress(find.text('Morning stretch'));
      await pumpTestFrames(tester);
      await tester.tap(find.text('Delete routine'));
      await pumpTestFrames(tester);

      var stored = await repository.getRoutineById(routineId);
      expect(stored!.trashedAt, isNotNull);
      expect(find.text('Routine moved to Trash.'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await pumpTestFrames(tester);

      stored = await repository.getRoutineById(routineId);
      expect(stored!.trashedAt, isNull);

      await cleanupWidgetTest(tester, dispose: db.close);
    });
  });
}
