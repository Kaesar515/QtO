import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/stats_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/glass_card.dart';

// --- Providers ---

final taskCompletionRateProvider = FutureProvider.autoDispose<double>((ref) {
  return ref.watch(statsRepositoryProvider).getWeeklyTaskCompletionRate();
});

final topStreaksProvider =
    FutureProvider.autoDispose<List<RoutineStreak>>((ref) {
  return ref.watch(statsRepositoryProvider).getTopRoutineStreaks();
});

final totalNotesProvider = FutureProvider.autoDispose<int>((ref) {
  return ref.watch(statsRepositoryProvider).totalNotesCount();
});

final notesThisWeekProvider = FutureProvider.autoDispose<int>((ref) {
  return ref.watch(statsRepositoryProvider).notesThisWeek();
});

final todayTasksProvider = FutureProvider.autoDispose<TodayTasksSummary>((ref) {
  return ref.watch(statsRepositoryProvider).todayTasksSummary();
});

final totalTasksCompletedProvider = FutureProvider.autoDispose<int>((ref) {
  return ref.watch(statsRepositoryProvider).totalTasksCompleted();
});

// --- Screen ---

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completionRateAsync = ref.watch(taskCompletionRateProvider);
    final topStreaksAsync = ref.watch(topStreaksProvider);
    final totalNotesAsync = ref.watch(totalNotesProvider);
    final notesWeekAsync = ref.watch(notesThisWeekProvider);
    final todayTasksAsync = ref.watch(todayTasksProvider);
    final totalDoneAsync = ref.watch(totalTasksCompletedProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // --- Header ---
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Overview',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          _weekLabel(),
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.45),
                          ),
                        ),
                      ],
                    ),
                    _CircleIconButton(
                      icon: Icons.menu,
                      onTap: () => Scaffold.of(context).openDrawer(),
                    ),
                  ],
                ),
              ),
            ),

            // --- Top stats: 2×2 mini cards ---
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Expanded(
                      child: _StatMiniCard(
                        icon: Icons.note_alt_outlined,
                        iconColor: AppTheme.primary,
                        label: 'Total Notes',
                        valueAsync: totalNotesAsync,
                        suffix: '',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatMiniCard(
                        icon: Icons.auto_awesome,
                        iconColor: Colors.purpleAccent,
                        label: 'Notes This Week',
                        valueAsync: notesWeekAsync,
                        suffix: '',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Expanded(
                      child: todayTasksAsync.when(
                        data: (summary) => _TodayTasksCard(summary: summary),
                        loading: () => const _LoadingCard(),
                        error: (e, __) => _ErrorCard(error: '$e'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatMiniCard(
                        icon: Icons.check_circle_outline,
                        iconColor: Colors.greenAccent.shade400,
                        label: 'All-time Done',
                        valueAsync: totalDoneAsync,
                        suffix: 'tasks',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),

            // --- Weekly task completion ---
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 0),
                child: _SectionLabel(label: 'WEEKLY FOCUS'),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Builder(builder: (context) {
                        return Text(
                          'Task Completion',
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.5),
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }),
                      const SizedBox(height: 12),
                      completionRateAsync.when(
                        data: (rate) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${(rate * 100).toInt()}%',
                                  style: const TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.bold,
                                    height: 1.0,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6.0),
                                  child: Text(
                                    rate >= 0.7
                                        ? '🔥 great week!'
                                        : rate >= 0.4
                                            ? '👍 keep going'
                                            : 'this week',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: rate >= 0.7
                                          ? Colors.greenAccent
                                          : AppTheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            LinearProgressIndicator(
                              value: rate,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.1),
                              color: rate >= 0.7
                                  ? Colors.greenAccent
                                  : AppTheme.primary,
                              borderRadius: BorderRadius.circular(6),
                              minHeight: 10,
                            ),
                          ],
                        ),
                        loading: () => const SizedBox(
                          height: 60,
                          child: Center(
                              child: CircularProgressIndicator(
                                  color: AppTheme.primary)),
                        ),
                        error: (e, st) => Text('Error: $e'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),

            // --- Routine Streaks ---
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: _SectionLabel(label: 'TOP ROUTINE STREAKS'),
              ),
            ),
            topStreaksAsync.when(
              data: (streaks) {
                final active = streaks.where((s) => s.streakDays > 0).toList();
                if (active.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24.0, vertical: 12),
                      child: Text(
                        'No active streaks yet. Start completing routines daily!',
                        style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.4)),
                      ),
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final streak = active[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: GlassCard(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.local_fire_department,
                                        color: Colors.orangeAccent),
                                    const SizedBox(width: 16),
                                    Text(
                                      streak.title,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color:
                                        AppTheme.primary.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: AppTheme.primary
                                            .withValues(alpha: 0.2)),
                                  ),
                                  child: Text(
                                    '${streak.streakDays} 🔥',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: active.length,
                    ),
                  ),
                );
              },
              loading: () => const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator())),
              error: (e, st) =>
                  SliverFillRemaining(child: Center(child: Text('Error: $e'))),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }

  String _weekLabel() {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: now.weekday - 1));
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return 'Week of ${months[start.month - 1]} ${start.day}';
  }
}

// --- Mini stat card (number + label) ---
class _StatMiniCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final AsyncValue<int> valueAsync;
  final String suffix;

  const _StatMiniCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.valueAsync,
    required this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 12),
          valueAsync.when(
            data: (v) => Text(
              suffix.isEmpty ? '$v' : '$v $suffix',
              style: const TextStyle(
                  fontSize: 28, fontWeight: FontWeight.bold, height: 1.0),
            ),
            loading: () => const SizedBox(
                height: 28,
                width: 28,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppTheme.primary)),
            error: (_, __) => const Text('–'),
          ),
          const SizedBox(height: 4),
          Text(
            label,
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

// --- Today tasks card ---
class _TodayTasksCard extends StatelessWidget {
  final TodayTasksSummary summary;
  const _TodayTasksCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final total = summary.total;
    final rate = total == 0 ? 0.0 : summary.completed / total;

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.today_outlined,
              color: Colors.blueAccent.shade100, size: 22),
          const SizedBox(height: 12),
          Text(
            total == 0 ? '–' : '${summary.completed}/$total',
            style: const TextStyle(
                fontSize: 28, fontWeight: FontWeight.bold, height: 1.0),
          ),
          const SizedBox(height: 4),
          Text(
            'Today\'s Tasks',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.5),
              fontWeight: FontWeight.w500,
            ),
          ),
          if (total > 0) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: rate,
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.1),
              color: rate == 1.0 ? Colors.greenAccent : Colors.blueAccent,
              borderRadius: BorderRadius.circular(4),
              minHeight: 4,
            ),
          ],
        ],
      ),
    );
  }
}

// --- Helper widgets ---
class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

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

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return const GlassCard(
      padding: EdgeInsets.all(28),
      child: Center(
        child:
            CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String error;
  const _ErrorCard({required this.error});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Text('Err: $error',
          style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surface : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
            color:
                isDark ? AppTheme.border : Colors.black.withValues(alpha: 0.1)),
      ),
      child: IconButton(
        icon: Icon(icon,
            size: 20,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
        onPressed: onTap,
        padding: EdgeInsets.zero,
      ),
    );
  }
}
