import 'package:mind_flow/domain/calendar_date.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/database/stats_repository.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/components/glass_card.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/state/app_shell_controller.dart';
import 'package:mind_flow/ui/state/stats_preferences.dart';

final statsChangesProvider = StreamProvider.autoDispose<int>((ref) =>
    ref.watch(statsRepositoryProvider).watchDashboardChanges());

final statsDashboardProvider =
    FutureProvider.autoDispose<StatsDashboardData>((ref) {
  ref.watch(statsChangesProvider);
  final includePersonalScore = ref.watch(showPersonalScoreProvider);
  return ref
      .watch(statsRepositoryProvider)
      .getDashboardData(includePersonalScore: includePersonalScore);
});

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = appL10n(context);
    final horizontalInset =
        responsiveHorizontalInset(MediaQuery.sizeOf(context).width);
    final dashboardAsync = ref.watch(statsDashboardProvider);
    final showPersonalScore = ref.watch(showPersonalScoreProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final padding = responsiveScreenPadding(constraints.maxWidth);
                  final isPhone = isPhoneLayout(constraints.maxWidth);

                  final titleBlock = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.overviewTitle,
                        style: TextStyle(
                          fontSize: isPhone ? 28 : 30,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Text(
                        _weekLabel(context),
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.45),
                        ),
                      ),
                    ],
                  );

                  const actionBlock = AppIconActionButton(
                    icon: Icons.menu_rounded,
                    onTap: openAppShellSettingsPanel,
                    surface: false,
                    size: 36,
                    iconSize: 30,
                    borderRadius: 14,
                  );

                  return Padding(
                    padding: padding,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: titleBlock),
                        const SizedBox(width: 12),
                        actionBlock,
                      ],
                    ),
                  );
                },
              ),
            ),
            dashboardAsync.when(
              data: (dashboard) {
                final hasRealInsights = dashboard.insights.any(
                  (insight) => insight.kind != RoutineInsightKind.empty,
                );
                return SliverList(
                delegate: SliverChildListDelegate(
                  [
                    Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: horizontalInset),
                      child: _OverviewGrid(dashboard: dashboard),
                    ),
                    if (showPersonalScore &&
                        dashboard.personalScore != null) ...[
                      const SizedBox(height: 24),
                      Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: horizontalInset),
                        child:
                            _PersonalScoreCard(score: dashboard.personalScore!),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalInset,
                        0,
                        horizontalInset,
                        12,
                      ),
                      child: _SectionLabel(label: l10n.statsRoutineSignals),
                    ),
                    Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: horizontalInset),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final compact =
                              useSingleColumnCards(constraints.maxWidth);
                          final cardWidth = compact
                              ? constraints.maxWidth
                              : (constraints.maxWidth - 12) / 2;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: cardWidth,
                                child: _CompletionWindowCard(
                                  summary: dashboard.routine7Day,
                                  accent: const Color(0xFF4BC48C),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth,
                                child: _CompletionWindowCard(
                                  summary: dashboard.routine30Day,
                                  accent: AppTheme.primary,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: horizontalInset),
                      child: _WeeklyRoutineProgressCard(
                        summary: dashboard.weeklyRoutineProgress,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: horizontalInset),
                      child: _RoutineHeatmapCard(heatmap: dashboard.heatmap),
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalInset,
                        0,
                        horizontalInset,
                        12,
                      ),
                      child: _SectionLabel(label: l10n.statsTaskHealth),
                    ),
                    Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: horizontalInset),
                      child: _TaskProductivityCard(
                          summary: dashboard.weeklyTaskProductivity),
                    ),
                    if (hasRealInsights) ...[
                      const SizedBox(height: 24),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalInset,
                          0,
                          horizontalInset,
                          12,
                        ),
                        child: _SectionLabel(label: l10n.statsInsights),
                      ),
                      Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: horizontalInset),
                        child: Column(
                          children: [
                            for (final insight in dashboard.insights) ...[
                              _InsightCard(insight: insight),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                    ],
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalInset,
                        12,
                        horizontalInset,
                        12,
                      ),
                      child: _SectionLabel(label: l10n.statsTopRoutineStreaks),
                    ),
                    Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: horizontalInset),
                      child: Column(
                        children: [
                          if (dashboard.topRoutineStreaks.isEmpty)
                            GlassCard(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                l10n.statsNoStreaks,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.55),
                                ),
                              ),
                            )
                          else
                            for (final streak
                                in dashboard.topRoutineStreaks.take(5)) ...[
                              _StreakCard(streak: streak),
                              const SizedBox(height: 12),
                            ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 100),
                  ],
                ),
              );
              },
              loading: () => const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              error: (e, __) => SliverFillRemaining(
                child: Center(child: Text('Error loading stats: $e')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _weekLabel(BuildContext context) {
    final now = DateTime.now();
    final start = now.shiftCalendarDays(-(now.weekday - 1));
    final formatted = DateFormat(
      'MMM d',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(start);
    return appL10n(context).statsWeekOf(formatted);
  }
}

class _OverviewGrid extends StatelessWidget {
  const _OverviewGrid({required this.dashboard});

  final StatsDashboardData dashboard;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final useTwoColumns = constraints.maxWidth >= 320;
        final cardWidth = useTwoColumns
            ? (constraints.maxWidth - 12) / 2
            : constraints.maxWidth;

        final cards = <Widget>[
          _MiniStatCard(
            icon: Icons.note_alt_outlined,
            accent: AppTheme.primary,
            label: l10n.statsTotalNotes,
            value: '${dashboard.totalNotes}',
            onTap: () => context.go('/notes'),
          ),
          _MiniStatCard(
            icon: Icons.auto_awesome,
            accent: AppTheme.secondary,
            label: l10n.statsNotesThisWeek,
            value: '${dashboard.notesThisWeek}',
            onTap: () => context.go('/notes'),
          ),
          _MiniStatCard(
            icon: Icons.today_outlined,
            accent: const Color(0xFF5A8CFF),
            label: l10n.statsTodayTasks,
            value: dashboard.todayTasks.total == 0
                ? '0'
                : '${dashboard.todayTasks.completed}/${dashboard.todayTasks.total}',
            onTap: () => context.go('/tasks'),
          ),
          _MiniStatCard(
            icon: Icons.check_circle_outline,
            accent: const Color(0xFF4BC48C),
            label: l10n.statsAllTimeDone,
            value: '${dashboard.totalTasksCompleted}',
            onTap: () => context.go('/tasks'),
          ),
        ];

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: AspectRatio(
                  aspectRatio: useTwoColumns ? 1.02 : 1.65,
                  child: card,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.5),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonalScoreCard extends StatelessWidget {
  const _PersonalScoreCard({required this.score});

  final PersonalScoreSummary score;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.statsPersonalScore,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.58),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${score.score}/100',
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.statsPersonalScoreSummary(
                    score.routineRate,
                    score.taskRate,
                    score.tasksCompletedToday,
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.58),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border:
                  Border.all(color: AppTheme.primary.withValues(alpha: 0.22)),
            ),
            child: Text(
              l10n.statsOptIn,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletionWindowCard extends StatelessWidget {
  const _CompletionWindowCard({
    required this.summary,
    required this.accent,
  });

  final CompletionWindowSummary summary;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _localizedWindowLabel(context, summary.label),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${(summary.rate * 100).round()}%',
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.statsScheduledRoutinesDone(
              summary.completed,
              summary.expected,
            ),
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: summary.rate,
            minHeight: 8,
            color: accent,
            backgroundColor:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
          ),
        ],
      ),
    );
  }

  String _localizedWindowLabel(BuildContext context, String label) {
    return switch (label) {
      'Last 7 days' => localizedText(
          context,
          en: 'Last 7 days',
          ar: 'آخر 7 أيام',
          de: 'Letzte 7 Tage',
          ru: 'Последние 7 дней',
        ),
      'Last 30 days' => localizedText(
          context,
          en: 'Last 30 days',
          ar: 'آخر 30 يومًا',
          de: 'Letzte 30 Tage',
          ru: 'Последние 30 дней',
        ),
      'This week' => localizedText(
          context,
          en: 'This week',
          ar: 'هذا الأسبوع',
          de: 'Diese Woche',
          ru: 'На этой неделе',
        ),
      _ => label,
    };
  }
}

class _WeeklyRoutineProgressCard extends StatelessWidget {
  const _WeeklyRoutineProgressCard({required this.summary});

  final CompletionWindowSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.statsWeeklyRoutineProgress,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.statsWeeklyRoutineProgressSubtitle(
              summary.completed,
              summary.expected,
            ),
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: summary.rate,
            minHeight: 10,
            color: const Color(0xFF4BC48C),
            backgroundColor:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
          ),
        ],
      ),
    );
  }
}

class _RoutineHeatmapCard extends StatelessWidget {
  const _RoutineHeatmapCard({required this.heatmap});

  final List<RoutineHeatmapCell> heatmap;

  @override
  Widget build(BuildContext context) {
    final visibleHeatmap =
        heatmap.length > 28 ? heatmap.sublist(heatmap.length - 28) : heatmap;
    final l10n = appL10n(context);

    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.statsRoutineHeatmap,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.statsRoutineHeatmapSubtitle,
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final cell in visibleHeatmap)
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: _heatmapColor(cell.ratio),
                    border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.06),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Color _heatmapColor(double ratio) {
    if (ratio >= 0.99) {
      return const Color(0xFF0F9D58);
    }
    if (ratio >= 0.6) {
      return const Color(0xFF4BC48C);
    }
    if (ratio > 0) {
      return const Color(0xFFB6E8CD);
    }
    return const Color(0xFF2A2D37);
  }
}

class _TaskProductivityCard extends StatelessWidget {
  const _TaskProductivityCard({required this.summary});

  final TaskProductivitySummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.statsWeeklyTaskProductivity,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _TaskMetric(
                  label: l10n.statsCompleted,
                  value: '${summary.completed}/${summary.total}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TaskMetric(
                  label: l10n.statsOverdue,
                  value: '${summary.overdue}',
                  accent: summary.overdue == 0
                      ? const Color(0xFF4BC48C)
                      : Colors.orangeAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: summary.rate,
            minHeight: 10,
            color: const Color(0xFF5A8CFF),
            backgroundColor:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
          ),
        ],
      ),
    );
  }
}

class _TaskMetric extends StatelessWidget {
  const _TaskMetric({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.insight});

  final RoutineInsightLine insight;

  @override
  Widget build(BuildContext context) {
    final title = _title(context);
    final detail = _detail(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.58),
            ),
          ),
        ],
      ),
    );
  }

  String _title(BuildContext context) {
    return switch (insight.kind) {
      RoutineInsightKind.mostConsistentRoutine => localizedText(
          context,
          en: 'Most consistent routine',
          ar: 'الروتين الأكثر ثباتًا',
          de: 'Konstanteste Routine',
          ru: 'Самая стабильная рутина',
        ),
      RoutineInsightKind.strongestRoutineDay => localizedText(
          context,
          en: 'Strongest routine day',
          ar: 'أقوى يوم للروتين',
          de: 'Stärkster Routinetag',
          ru: 'Самый сильный день рутины',
        ),
      RoutineInsightKind.weakestRoutineDay => localizedText(
          context,
          en: 'Weakest routine day',
          ar: 'أضعف يوم للروتين',
          de: 'Schwächster Routinetag',
          ru: 'Самый слабый день рутины',
        ),
      RoutineInsightKind.empty => localizedText(
          context,
          en: 'Routine insights will grow here',
          ar: 'ستظهر رؤى الروتين هنا',
          de: 'Routine-Einblicke erscheinen hier',
          ru: 'Здесь появятся выводы по рутине',
        ),
    };
  }

  String _detail(BuildContext context) {
    return switch (insight.kind) {
      RoutineInsightKind.mostConsistentRoutine => localizedText(
          context,
          en:
              '${insight.routineTitle ?? localizedText(context, en: 'This routine', ar: 'هذا الروتين', de: 'Diese Routine', ru: 'Эта рутина')} stayed at ${insight.percent ?? 0}% over the last 30 days.',
          ar:
              '${insight.routineTitle ?? 'هذا الروتين'} حافظ على ${insight.percent ?? 0}% خلال آخر 30 يومًا.',
          de:
              '${insight.routineTitle ?? 'Diese Routine'} lag in den letzten 30 Tagen bei ${insight.percent ?? 0}%.',
          ru:
              '${insight.routineTitle ?? 'Эта рутина'} держалась на уровне ${insight.percent ?? 0}% за последние 30 дней.',
        ),
      RoutineInsightKind.strongestRoutineDay => localizedText(
          context,
          en:
              '${_weekdayLabel(context)} has the best completion rhythm at ${insight.percent ?? 0}%.',
          ar:
              '${_weekdayLabel(context)} لديه أفضل إيقاع إنجاز بنسبة ${insight.percent ?? 0}%.',
          de:
              '${_weekdayLabel(context)} hat mit ${insight.percent ?? 0}% den besten Erledigungsrhythmus.',
          ru:
              '${_weekdayLabel(context)} показывает лучший ритм выполнения: ${insight.percent ?? 0}%.',
        ),
      RoutineInsightKind.weakestRoutineDay => localizedText(
          context,
          en:
              '${_weekdayLabel(context)} is currently the easiest day to miss at ${insight.percent ?? 0}%.',
          ar:
              '${_weekdayLabel(context)} هو حاليًا اليوم الأسهل للفوات بنسبة ${insight.percent ?? 0}%.',
          de:
              '${_weekdayLabel(context)} ist derzeit mit ${insight.percent ?? 0}% am leichtesten zu verpassen.',
          ru:
              '${_weekdayLabel(context)} сейчас легче всего пропустить: ${insight.percent ?? 0}%.',
        ),
      RoutineInsightKind.empty => localizedText(
          context,
          en: 'Complete a few routine days to unlock trend analysis.',
          ar: 'أكمل بعض أيام الروتين لفتح تحليل الاتجاهات.',
          de: 'Erledige einige Routinetage, um Trendanalysen freizuschalten.',
          ru: 'Завершите несколько дней рутины, чтобы открыть анализ тенденций.',
        ),
    };
  }

  String _weekdayLabel(BuildContext context) {
    final weekday = insight.weekday ?? DateTime.monday;
    final base = DateTime(2024, 1, 1).shiftCalendarDays(weekday - 1);
    return DateFormat(
      'EEE',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(base);
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak});

  final RoutineStreak streak;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    return GlassCard(
      onTap: () => context.go('/routine'),
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  streak.title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.statsStreakLast30Days(
                    streak.scheduleSummary,
                    (streak.completionRate * 100).round(),
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(999),
              border:
                  Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
            ),
            child: Text(
              l10n.statsStreakDays(streak.streakDays),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 2,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
      ),
    );
  }
}
