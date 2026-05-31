import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart' show databaseProvider;
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';
import 'package:mind_flow/ui/widgets/task_editor_dialog.dart';

import '../helpers/widget_test_harness.dart';

void main() {
  group('TaskEditorDialog', () {
    late AppDatabase db;
    late TasksRepository tasksRepository;
    var cleanupRegistered = false;
    var cleanedUp = false;
    List<AppLabel> labelRecords = const <AppLabel>[];

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      tasksRepository = TasksRepository(db);
      cleanupRegistered = false;
      cleanedUp = false;
      labelRecords = const <AppLabel>[];
    });

    Future<void> cleanupDialog(WidgetTester tester) async {
      if (cleanedUp) return;
      cleanedUp = true;
      await cleanupWidgetTest(tester, dispose: db.close);
    }

    Future<void> pumpDialog(
      WidgetTester tester, {
      TaskEditorDialog dialog = const TaskEditorDialog(),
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
            databaseProvider.overrideWithValue(db),
            allLabelRecordsProvider.overrideWith(
              (ref) => Stream.value(labelRecords),
            ),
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

    Future<void> pressSave(WidgetTester tester) async {
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save'),
      );
      button.onPressed?.call();
      await pumpTestFrames(tester);
    }

    testWidgets('shows reusable labels and tomorrow instead of backlog',
        (tester) async {
      labelRecords = _testLabels('Work', 'Errand');

      await pumpDialog(tester);

      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('Backlog'), findsNothing);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Errand'), findsOneWidget);

      await cleanupDialog(tester);
    });

    testWidgets('saving encodes selected labels and tomorrow placement',
        (tester) async {
      labelRecords = _testLabels('Work');

      await pumpDialog(tester);

      await tester.enterText(find.byType(TextField).first, 'Prepare slides');
      await tester.tap(find.widgetWithText(FilterChip, 'Work'));
      await pumpTestFrames(tester);
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Tomorrow'));
      await pumpTestFrames(tester);
      await pressSave(tester);

      final task = await tasksRepository.getTaskById(1);
      expect(task, isNotNull);
      expect(task!.category, 'Work');
      expect(task.placement, TaskPlacement.scheduled.value);

      final now = DateTime.now();
      final tomorrow =
          DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
      expect(
        DateTime(task.dueAt!.year, task.dueAt!.month, task.dueAt!.day),
        tomorrow,
      );

      await cleanupDialog(tester);
    });

    testWidgets('saving can attach an at-due-time reminder', (tester) async {
      final dueAt = DateTime(2026, 3, 24, 15, 30);

      await pumpDialog(
        tester,
        dialog: TaskEditorDialog(
          initialDueAt: dueAt,
          initialReminderAt: dueAt,
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'Call back');
      await pressSave(tester);

      final task = await tasksRepository.getTaskById(1);
      expect(task, isNotNull);
      expect(task!.reminderAt, dueAt);

      await cleanupDialog(tester);
    });

    testWidgets('uses paired columns on large tablets', (tester) async {
      await pumpDialog(
        tester,
        size: const Size(1366, 1024),
      );

      final labels = tester.getTopLeft(find.text('Labels'));
      final priority = tester.getTopLeft(find.text('Priority'));

      expect((labels.dy - priority.dy).abs(), lessThan(24));
      expect(priority.dx, greaterThan(labels.dx + 220));

      await cleanupDialog(tester);
    });

    testWidgets('localizes task creation copy in German', (tester) async {
      await pumpDialog(
        tester,
        locale: const Locale('de'),
      );

      expect(find.text('Neue Aufgabe'), findsOneWidget);
      expect(find.text('Was muss erledigt werden?'), findsOneWidget);
      expect(find.text('Aufgabennotiz'), findsOneWidget);
      expect(find.text('Priorität'), findsOneWidget);
      expect(find.text('Einordnung'), findsOneWidget);
      expect(find.text('Morgen'), findsOneWidget);
      expect(find.text('What needs to be done?'), findsNothing);
      expect(find.text('Priority'), findsNothing);

      await cleanupDialog(tester);
    });

    testWidgets('focuses the title field when creating a new task',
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

    testWidgets('keeps the task editor body visible with the keyboard open',
        (tester) async {
      await pumpDialog(
        tester,
        size: const Size(412, 915),
      );
      final baselineTop = tester.getTopLeft(find.text('New Task')).dy;

      await pumpDialog(
        tester,
        size: const Size(412, 915),
        viewInsets: const FakeViewPadding(bottom: 296),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('What needs to be done?'), findsOneWidget);
      expect(find.text('Task note'), findsOneWidget);
      expect(find.text('Labels'), findsOneWidget);
      expect(
        (tester.getTopLeft(find.text('New Task')).dy - baselineTop).abs(),
        lessThan(120),
      );

      await cleanupDialog(tester);
    });
  });
}

List<AppLabel> _testLabels(String first, [String? second]) {
  final now = DateTime(2026, 4, 15, 12);
  return <AppLabel>[
    AppLabel(name: first, createdAt: now),
    if (second != null) AppLabel(name: second, createdAt: now),
  ];
}
