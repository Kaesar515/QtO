import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/database/stats_repository.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/screens/stats_screen.dart';
import 'package:mind_flow/ui/state/stats_preferences.dart';

import '../helpers/widget_test_harness.dart';

void main() {
  const dashboard = StatsDashboardData(
    totalNotes: 17,
    notesThisWeek: 17,
    todayTasks: TodayTasksSummary(0, 0),
    totalTasksCompleted: 0,
    weeklyTaskCompletionRate: 0,
    topRoutineStreaks: <RoutineStreak>[],
    routine7Day: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'Last 7 days',
    ),
    routine30Day: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'Last 30 days',
    ),
    weeklyRoutineProgress: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'This week',
    ),
    heatmap: <RoutineHeatmapCell>[],
    weeklyTaskProductivity: TaskProductivitySummary(
      completed: 0,
      total: 0,
      overdue: 0,
    ),
    insights: <RoutineInsightLine>[
      RoutineInsightLine(kind: RoutineInsightKind.empty),
    ],
    personalScore: null,
  );

  const dashboardWithPersonalScore = StatsDashboardData(
    totalNotes: 17,
    notesThisWeek: 17,
    todayTasks: TodayTasksSummary(0, 0),
    totalTasksCompleted: 0,
    weeklyTaskCompletionRate: 0,
    topRoutineStreaks: <RoutineStreak>[],
    routine7Day: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'Last 7 days',
    ),
    routine30Day: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'Last 30 days',
    ),
    weeklyRoutineProgress: CompletionWindowSummary(
      completed: 0,
      expected: 0,
      label: 'This week',
    ),
    heatmap: <RoutineHeatmapCell>[],
    weeklyTaskProductivity: TaskProductivitySummary(
      completed: 0,
      total: 0,
      overdue: 0,
    ),
    insights: <RoutineInsightLine>[
      RoutineInsightLine(kind: RoutineInsightKind.empty),
    ],
    personalScore: PersonalScoreSummary(
      score: 84,
      routineRate: 90,
      taskRate: 75,
      tasksCompletedToday: 3,
    ),
  );

  Future<void> pumpStatsScreen(
    WidgetTester tester, {
    StatsDashboardData data = dashboard,
    bool showPersonalScore = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          statsDashboardProvider.overrideWith((ref) async => data),
          initialShowPersonalScoreProvider.overrideWith(
            (ref) => showPersonalScore,
          ),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.darkTheme,
          home: const StatsScreen(),
        ),
      ),
    );
    await pumpTestFrames(tester);
  }

  testWidgets('stats top overview uses compact two-up cards on phone width',
      (tester) async {
    await pumpStatsScreen(tester);

    final totalNotesRect = tester.getRect(find.text('Total Notes'));
    final notesThisWeekRect = tester.getRect(find.text('Notes This Week'));
    final todayTasksRect = tester.getRect(find.text('Today Tasks'));
    final allTimeDoneRect = tester.getRect(find.text('All-time Done'));

    expect((notesThisWeekRect.top - totalNotesRect.top).abs(), lessThan(20));
    expect(notesThisWeekRect.left, greaterThan(totalNotesRect.right));
    expect((allTimeDoneRect.top - todayTasksRect.top).abs(), lessThan(20));
    expect(allTimeDoneRect.left, greaterThan(todayTasksRect.right));

    final screenWidth = tester.view.physicalSize.width;
    expect(totalNotesRect.width, lessThan(screenWidth * 0.7));
    expect(todayTasksRect.width, lessThan(screenWidth * 0.7));
  });

  testWidgets('stats overview heading uses the calmer compact title size',
      (tester) async {
    await pumpStatsScreen(tester);

    final title = tester.widget<Text>(find.text('Overview'));
    expect(title.style?.fontSize, 28);
  });

  testWidgets('stats hides the insights section when only placeholder insight exists',
      (tester) async {
    await pumpStatsScreen(tester);

    expect(find.text('Insights'), findsNothing);
    expect(find.text('Routine insights will grow here'), findsNothing);
  });

  testWidgets('stats hides the personal score card when disabled', (
    tester,
  ) async {
    await pumpStatsScreen(
      tester,
      data: dashboardWithPersonalScore,
      showPersonalScore: false,
    );

    expect(find.text('84/100'), findsNothing);
  });

  testWidgets('stats shows the personal score card when enabled', (tester) async {
    await pumpStatsScreen(
      tester,
      data: dashboardWithPersonalScore,
      showPersonalScore: true,
    );

    expect(find.text('84/100'), findsOneWidget);
  });
}
