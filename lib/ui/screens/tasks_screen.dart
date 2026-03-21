import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/custom_checkbox.dart';
import 'package:mind_flow/ui/components/glass_card.dart';

enum _TaskScope { today, week, day }

final selectedDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

final selectedTaskScopeProvider = StateProvider<_TaskScope>((ref) {
  return _TaskScope.today;
});

final tasksForSelectionProvider = StreamProvider.autoDispose<List<Task>>((ref) {
  final scope = ref.watch(selectedTaskScopeProvider);
  final date = ref.watch(selectedDateProvider);
  final repo = ref.watch(tasksRepositoryProvider);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  switch (scope) {
    case _TaskScope.today:
      return repo.watchTodayTasks(today);
    case _TaskScope.week:
      return repo.watchWeekTasks(date);
    case _TaskScope.day:
      return repo.watchTasksByDate(date);
  }
});

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(tasksForSelectionProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final scope = ref.watch(selectedTaskScopeProvider);

    final today = DateTime.now();
    final todayNorm = DateTime(today.year, today.month, today.day);
    final selectedNorm = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    final headerDate = scope == _TaskScope.today ? todayNorm : selectedNorm;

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
                          'Tasks',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          scope == _TaskScope.week
                              ? 'Week of ${_formatHeaderDate(headerDate)}'
                              : _formatHeaderDate(headerDate),
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.45),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        _CircleIconButton(
                          icon: Icons.calendar_today_outlined,
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: selectedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2030),
                              builder: (context, child) => Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: Theme.of(context).colorScheme.copyWith(
                                    primary: AppTheme.primary,
                                    onPrimary: Colors.black,
                                  ),
                                ),
                                child: child!,
                              ),
                            );
                            if (picked != null) {
                              ref.read(selectedDateProvider.notifier).state =
                                  DateTime(picked.year, picked.month, picked.day);
                            }
                          },
                        ),
                        const SizedBox(width: 12),
                        _CircleIconButton(
                          icon: Icons.menu,
                          onTap: () => Scaffold.of(context).openDrawer(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // --- Scope Navigator ---
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 4),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _ScopeChip(
                          label: 'Today',
                          isActive: scope == _TaskScope.today,
                          onTap: () {
                            ref.read(selectedTaskScopeProvider.notifier).state =
                                _TaskScope.today;
                            ref.read(selectedDateProvider.notifier).state = todayNorm;
                          },
                        ),
                        _ScopeChip(
                          label: 'Week',
                          isActive: scope == _TaskScope.week,
                          onTap: () => ref.read(selectedTaskScopeProvider.notifier).state =
                              _TaskScope.week,
                        ),
                        _ScopeChip(
                          label: 'Specific day',
                          isActive: scope == _TaskScope.day,
                          onTap: () => ref.read(selectedTaskScopeProvider.notifier).state =
                              _TaskScope.day,
                        ),
                      ],
                    ),
                    if (scope == _TaskScope.day) ...[
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _CircleIconButton(
                            icon: Icons.chevron_left,
                            onTap: () {
                              final cur = ref.read(selectedDateProvider);
                              ref.read(selectedDateProvider.notifier).state =
                                  cur.subtract(const Duration(days: 1));
                            },
                          ),
                          _DateNavigator(
                            label: 'Yesterday',
                            isActive:
                                selectedNorm == todayNorm.subtract(const Duration(days: 1)),
                            onTap: () => ref.read(selectedDateProvider.notifier).state =
                                todayNorm.subtract(const Duration(days: 1)),
                          ),
                          _DateNavigator(
                            label: 'Today',
                            isActive: selectedNorm == todayNorm,
                            onTap: () =>
                                ref.read(selectedDateProvider.notifier).state = todayNorm,
                          ),
                          _DateNavigator(
                            label: 'Tomorrow',
                            isActive:
                                selectedNorm == todayNorm.add(const Duration(days: 1)),
                            onTap: () => ref.read(selectedDateProvider.notifier).state =
                                todayNorm.add(const Duration(days: 1)),
                          ),
                          _CircleIconButton(
                            icon: Icons.chevron_right,
                            onTap: () {
                              final cur = ref.read(selectedDateProvider);
                              ref.read(selectedDateProvider.notifier).state =
                                  cur.add(const Duration(days: 1));
                            },
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // --- Section label ---
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                child: Builder(builder: (context) {
                  final theme = Theme.of(context);
                  return Text(
                    'FOCUS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                  );
                }),
              ),
            ),

            // --- Task List ---
            tasksAsync.when(
              data: (tasks) {
                if (tasks.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(48.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline,
                                size: 64,
                                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.2)),
                            const SizedBox(height: 16),
                            Text(
                              'All clear!',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              scope == _TaskScope.today
                                  ? 'No tasks for today.'
                                  : scope == _TaskScope.week
                                      ? 'No tasks for this week.'
                                      : 'No tasks for this day. Tap + to add one.',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final task = tasks[index];
                        final isCompleted = task.status == 'completed';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: Dismissible(
                            key: ValueKey(task.id),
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
                              ref.read(tasksRepositoryProvider).deleteTask(task.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Task "${task.title}" deleted'),
                                  behavior: SnackBarBehavior.floating,
                                  action: SnackBarAction(
                                    label: 'UNDO',
                                    textColor: AppTheme.primary,
                                    onPressed: () {
                                      ref.read(tasksRepositoryProvider).addTask(
                                            title: task.title,
                                            details: task.details,
                                            category: task.category,
                                            dueAt: task.dueAt,
                                            status: task.status,
                                            placement: TaskPlacement.fromValue(task.placement),
                                          );
                                    },
                                  ),
                                ),
                              );
                            },
                            child: GlassCard(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  CustomCheckbox(
                                    value: isCompleted,
                                    onChanged: (v) {
                                      ref.read(tasksRepositoryProvider).updateTask(
                                            task.copyWith(
                                                status: v == true ? 'completed' : 'pending'),
                                          );
                                    },
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Builder(builder: (context) {
                                      final theme = Theme.of(context);
                                      final onSurface = theme.colorScheme.onSurface;
                                      return Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            task.title,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              decoration: isCompleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: isCompleted
                                                  ? onSurface.withValues(alpha: 0.3)
                                                  : onSurface,
                                            ),
                                          ),
                                          if (task.category != null ||
                                              task.dueAt != null) ...[
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                if (task.category != null) ...[
                                                  Icon(Icons.label_outline,
                                                      size: 12,
                                                      color: onSurface.withValues(alpha: 0.4)),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    task.category!,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: onSurface.withValues(alpha: 0.5),
                                                    ),
                                                  ),
                                                ],
                                                if (task.category != null &&
                                                    task.dueAt != null)
                                                  Text(
                                                    ' • ',
                                                    style: TextStyle(
                                                        color: onSurface.withValues(alpha: 0.4)),
                                                  ),
                                                if (task.dueAt != null) ...[
                                                  Icon(Icons.access_time,
                                                      size: 12,
                                                      color: AppTheme.primary.withValues(alpha: 0.8)),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    TimeOfDay.fromDateTime(task.dueAt!)
                                                        .format(context),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: AppTheme.primary.withValues(alpha: 0.9),
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                                if (task.placement == TaskPlacement.today.value ||
                                                    task.placement == TaskPlacement.week.value) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: AppTheme.primary
                                                          .withValues(alpha: 0.12),
                                                      borderRadius:
                                                          BorderRadius.circular(999),
                                                    ),
                                                    child: Text(
                                                      task.placement.toUpperCase(),
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w700,
                                                        color: AppTheme.primary,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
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
                      childCount: tasks.length,
                    ),
                  ),
                );
              },
              loading: () => const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              error: (err, stack) => SliverFillRemaining(
                child: Center(child: Text('Error: $err')),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddTaskModal(context, ref),
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 32),
      ),
    );
  }

  // --- Add Task Modal with Date + Time pickers ---
  void _showAddTaskModal(BuildContext context, WidgetRef ref) {
    final titleController = TextEditingController();
    final categoryController = TextEditingController();
    final selectedDate = ref.read(selectedDateProvider);

    // Local state for the picked date/time inside the modal
    DateTime pickedDate = selectedDate;
    TimeOfDay? pickedTime;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final theme = Theme.of(context);
            final dimColor = theme.colorScheme.onSurface.withValues(alpha: 0.3);

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'New Task',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title
                  TextField(
                    controller: titleController,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'What needs to be done?',
                      hintStyle: TextStyle(color: dimColor),
                      border: InputBorder.none,
                    ),
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 8),

                  // Category
                  TextField(
                    controller: categoryController,
                    decoration: InputDecoration(
                      hintText: 'Category (e.g. Work, Personal)',
                      hintStyle: TextStyle(color: dimColor),
                      border: InputBorder.none,
                      icon: Icon(Icons.label_outline,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),

                  // Date + Time row
                  Row(
                    children: [
                      // Date chip
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: pickedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2030),
                              builder: (context, child) => Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: theme.colorScheme.copyWith(
                                    primary: AppTheme.primary,
                                    onPrimary: Colors.black,
                                  ),
                                ),
                                child: child!,
                              ),
                            );
                            if (picked != null) {
                              setModalState(() {
                                pickedDate = DateTime(picked.year, picked.month, picked.day);
                              });
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.calendar_today, size: 16, color: AppTheme.primary),
                                const SizedBox(width: 8),
                                Text(
                                  _formatChipDate(pickedDate),
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Time chip
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: pickedTime ?? TimeOfDay.now(),
                              builder: (context, child) => Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: theme.colorScheme.copyWith(
                                    primary: AppTheme.primary,
                                    onPrimary: Colors.black,
                                  ),
                                ),
                                child: child!,
                              ),
                            );
                            if (picked != null) {
                              setModalState(() => pickedTime = picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: pickedTime != null
                                  ? AppTheme.primary.withValues(alpha: 0.1)
                                  : theme.colorScheme.onSurface.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: pickedTime != null
                                    ? AppTheme.primary.withValues(alpha: 0.2)
                                    : theme.colorScheme.onSurface.withValues(alpha: 0.1),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.access_time,
                                    size: 16,
                                    color: pickedTime != null
                                        ? AppTheme.primary
                                        : dimColor),
                                const SizedBox(width: 8),
                                Text(
                                  pickedTime != null
                                      ? pickedTime!.format(context)
                                      : 'Set time',
                                  style: TextStyle(
                                    color: pickedTime != null ? AppTheme.primary : dimColor,
                                    fontWeight: pickedTime != null
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Actions
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text('CANCEL',
                            style: TextStyle(
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.4))),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          final title = titleController.text.trim();
                          if (title.isEmpty) return;

                          // Combine date + time into a single DateTime
                          DateTime? dueAt = pickedDate;
                          if (pickedTime != null) {
                            dueAt = DateTime(
                              pickedDate.year,
                              pickedDate.month,
                              pickedDate.day,
                              pickedTime!.hour,
                              pickedTime!.minute,
                            );
                          }

                          ref.read(tasksRepositoryProvider).addTask(
                                title: title,
                                category: categoryController.text.trim().isEmpty
                                    ? null
                                    : categoryController.text.trim(),
                                dueAt: dueAt,
                              );
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
                        child: const Text('SAVE',
                            style: TextStyle(
                                color: Colors.black, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatHeaderDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${days[d.weekday - 1]}, ${months[d.month - 1]} ${d.day}';
  }

  String _formatChipDate(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final norm = DateTime(d.year, d.month, d.day);
    if (norm == today) return 'Today';
    if (norm == tomorrow) return 'Tomorrow';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[d.month - 1]} ${d.day}';
  }
}

// --- Reusable Widgets ---

class _DateNavigator extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _DateNavigator({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
              color: isActive ? onSurface : onSurface.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(height: 4),
          if (isActive)
            Container(
              width: 4,
              height: 4,
              decoration: const BoxDecoration(
                color: AppTheme.primary,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ScopeChip({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: isActive
              ? AppTheme.primary.withValues(alpha: 0.14)
              : Colors.transparent,
          border: Border.all(
            color: isActive
                ? AppTheme.primary.withValues(alpha: 0.35)
                : Theme.of(context).colorScheme.outline.withValues(alpha: 0.16),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive
                ? AppTheme.primary
                : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.62),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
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
        border:
            Border.all(color: isDark ? AppTheme.border : Colors.black.withValues(alpha: 0.1)),
      ),
      child: IconButton(
        icon: Icon(icon,
            size: 20, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
        onPressed: onTap,
        padding: EdgeInsets.zero,
      ),
    );
  }
}
