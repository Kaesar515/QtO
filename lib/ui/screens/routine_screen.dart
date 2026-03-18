import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/custom_checkbox.dart';
import 'package:mind_flow/ui/components/glass_card.dart';

final selectedDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

// Correct Riverpod Approach without RxDart
final activeRoutinesProvider = StreamProvider.autoDispose<List<RoutineItem>>((ref) {
  return ref.watch(routinesRepositoryProvider).watchAllActiveRoutines();
});

final todayLogsProvider = StreamProvider.autoDispose<List<RoutineLog>>((ref) {
  return ref.watch(routinesRepositoryProvider).watchLogsForDay(DateTime.now());
});

class RoutineScreen extends ConsumerWidget {
  const RoutineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routinesAsync = ref.watch(activeRoutinesProvider);
    final logsAsync = ref.watch(todayLogsProvider);
    
    final today = DateTime.now();

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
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
                          'Routine',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          "${_weekdayName(today.weekday)}, ${_monthName(today.month)} ${today.day}",
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        routinesAsync.when(
                          data: (routines) => logsAsync.when(
                            data: (logs) {
                              final completedCount = logs.where((l) => l.completed).length;
                              final totalCount = routines.length;
                              return Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppTheme.primary, width: 2),
                                ),
                                child: Center(
                                  child: Text(
                                    '$completedCount/$totalCount',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                              );
                            },
                            loading: () => const SizedBox.shrink(),
                            error: (_, __) => const SizedBox.shrink(),
                          ),
                          loading: () => const SizedBox.shrink(),
                          error: (_, __) => const SizedBox.shrink(),
                        ),
                        const SizedBox(width: 12),
                        _CircleIconButton(
                          icon: Icons.menu,
                          onTap: () {
                            Scaffold.of(context).openDrawer();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                child: Builder(builder: (context) {
                  return Text(
                    'DAILY HABITS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                  );
                }),
              ),
            ),
            routinesAsync.when(
              data: (routines) {
                if (routines.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(48.0),
                      child: Center(
                        child: Text(
                          'No active habits. Create one below!',
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4)),
                        ),
                      ),
                    ),
                  );
                }

                return logsAsync.when(
                  data: (logs) {
                    final completedIds = logs.where((l) => l.completed).map((l) => l.routineItemId).toSet();
                    
                    return SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final routine = routines[index];
                            final isCompleted = completedIds.contains(routine.id);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: Dismissible(
                                key: ValueKey('routine_${routine.id}'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(Icons.delete, color: Colors.redAccent),
                                ),
                                onDismissed: (_) {
                                  ref.read(routinesRepositoryProvider).deleteRoutine(routine.id);
                                },
                                child: GlassCard(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      CustomCheckbox(
                                        value: isCompleted, 
                                        onChanged: (v) {
                                          ref.read(routinesRepositoryProvider).toggleRoutineCompletion(
                                            routine.id, 
                                            today, 
                                            v ?? false,
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Builder(builder: (context) {
                                          final onSurface = Theme.of(context).colorScheme.onSurface;
                                          return Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                routine.title,
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w600,
                                                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                                                  color: isCompleted ? onSurface.withValues(alpha: 0.3) : onSurface,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.local_fire_department, 
                                                    size: 14, 
                                                    color: isCompleted ? AppTheme.primary : onSurface.withValues(alpha: 0.4),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    routine.details ?? 'Daily',
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      color: isCompleted ? AppTheme.primary : onSurface.withValues(alpha: 0.5),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          );
                                        }),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                          childCount: routines.length,
                        ),
                      ),
                    );
                  },
                  loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
                  error: (e, st) => SliverFillRemaining(child: Center(child: Text('Error: $e'))),
                );
              },
              loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: AppTheme.primary))),
              error: (e, st) => SliverFillRemaining(child: Center(child: Text('Error loading routines: $e'))),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddRoutineModal(context, ref),
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 32),
      ),
    );
  }

  void _showAddRoutineModal(BuildContext context, WidgetRef ref) {
    final titleController = TextEditingController();
    final detailsController = TextEditingController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final theme = Theme.of(context);
        final dimColor = theme.colorScheme.onSurface.withValues(alpha: 0.3);
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'New Habit',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: titleController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'What habit do you want to build?',
                  hintStyle: TextStyle(color: dimColor),
                  border: InputBorder.none,
                ),
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: detailsController,
                decoration: InputDecoration(
                  hintText: 'Details (e.g. 15 min, 2 liters)',
                  hintStyle: TextStyle(color: dimColor),
                  border: InputBorder.none,
                  icon: Icon(Icons.short_text, color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('CANCEL', style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.4))),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      final title = titleController.text.trim();
                      if (title.isEmpty) return;

                      ref.read(routinesRepositoryProvider).addRoutine(
                        title: title,
                        details: detailsController.text.trim().isEmpty ? null : detailsController.text.trim(),
                      );
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
                    child: const Text('SAVE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

String _weekdayName(int weekday) {
  const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  if (weekday >= 1 && weekday <= 7) return days[weekday - 1];
  return '';
}

String _monthName(int month) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  if (month >= 1 && month <= 12) return months[month - 1];
  return '';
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
        border: Border.all(color: isDark ? AppTheme.border : Colors.black.withValues(alpha: 0.1)),
      ),
      child: IconButton(
        icon: Icon(icon, size: 20, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
        onPressed: onTap,
        padding: EdgeInsets.zero,
      ),
    );
  }
}
