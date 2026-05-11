import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/components/app_menu_option_row.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/components/custom_checkbox.dart';
import 'package:mind_flow/ui/components/glass_card.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/state/app_shell_controller.dart';
import 'package:mind_flow/ui/widgets/note_editor_dialog.dart';
import 'package:mind_flow/ui/widgets/task_calendar_dialog.dart';
import 'package:mind_flow/ui/widgets/task_detail_sheet.dart';
import 'package:mind_flow/ui/widgets/task_editor_dialog.dart';

enum _TaskScope { today, week, day }

enum _TaskSortMode { manual, priority, dueDate, title }

enum _TaskMenuAction {
  moveYesterday,
  moveToday,
  moveTomorrow,
  moveWeek,
  moveTop,
  moveBottom,
  openDetails,
  edit,
  archive,
  delete,
}

final selectedDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

final selectedTaskScopeProvider = StateProvider<_TaskScope>((ref) {
  return _TaskScope.today;
});

final selectedTaskPriorityFilterProvider =
    StateProvider<TaskPriority?>((ref) => null);
final selectedTaskSortProvider =
    StateProvider<_TaskSortMode>((ref) => _TaskSortMode.manual);
final archivedTasksProvider = StreamProvider.autoDispose<List<Task>>((ref) {
  return ref.watch(tasksRepositoryProvider).watchArchivedTasks();
});
final allActiveTasksProvider = StreamProvider.autoDispose<List<Task>>((ref) {
  return ref.watch(tasksRepositoryProvider).watchAllTasks();
});
final taskDayKeysProvider = StreamProvider.autoDispose<Set<String>>((ref) {
  return ref.watch(tasksRepositoryProvider).watchTaskDayKeys();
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

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  int? _draggingTaskId;
  int? _expandedTaskId;

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final horizontalInset =
        responsiveHorizontalInset(MediaQuery.sizeOf(context).width);
    final tasksAsync = ref.watch(tasksForSelectionProvider);
    final allActiveTasks = ref.watch(allActiveTasksProvider).asData?.value;
    final archivedTasksAsync = ref.watch(archivedTasksProvider);
    final taskDayKeys =
        ref.watch(taskDayKeysProvider).asData?.value ?? const <String>{};
    final selectedDate = ref.watch(selectedDateProvider);
    final scope = ref.watch(selectedTaskScopeProvider);
    final priorityFilter = ref.watch(selectedTaskPriorityFilterProvider);
    final sortMode = ref.watch(selectedTaskSortProvider);

    final now = DateTime.now();
    final todayNorm = DateTime(now.year, now.month, now.day);
    final selectedNorm =
        DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    final headerDate = scope == _TaskScope.today ? todayNorm : selectedNorm;
    final summarySourceTasks = tasksAsync.valueOrNull ?? const <Task>[];
    final summaryTasks = _sortAndFilterTasks(
      summarySourceTasks,
      priorityFilter: priorityFilter,
      sortMode: sortMode,
    );
    final remainingCount =
        summaryTasks.where((task) => task.status != 'completed').length;
    final totalCount = summaryTasks.length;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final padding = responsiveScreenPadding(constraints.maxWidth);
                  final isPhone = isPhoneLayout(constraints.maxWidth);
                  final isCompactPhone = constraints.maxWidth < 340;
                  final actionSpacing = isCompactPhone
                      ? 6.0
                      : isPhone
                          ? 8.0
                          : 12.0;
                  final titleFontSize = isCompactPhone
                      ? 24.0
                      : isPhone
                          ? 28.0
                          : 32.0;
                  final headerGap = isCompactPhone ? 6.0 : 10.0;
                  final actionButtonSize = isCompactPhone
                      ? 36.0
                      : isPhone
                          ? 40.0
                          : 44.0;
                  final actionIconSize = isCompactPhone
                      ? 20.0
                      : isPhone
                          ? 22.0
                          : 24.0;

                  final titleBlock = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              l10n.tasksTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: titleFontSize,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.5,
                              ),
                            ),
                            SizedBox(width: headerGap),
                            _InlineHeaderCount(
                              current: remainingCount,
                              total: totalCount,
                              fontSize: isCompactPhone ? 15 : 16,
                              onTap: () => _showRemainingSummary(
                                remainingCount,
                                totalCount,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        scope == _TaskScope.week
                            ? l10n.taskWeekOf(
                                _formatHeaderDate(context, headerDate),
                              )
                            : _formatHeaderDate(context, headerDate),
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

                  final actionButtons = <Widget>[
                    AppIconActionButton(
                      icon: Icons.calendar_today_outlined,
                      onTap: () => _showTaskCalendar(
                        context,
                        selectedNorm,
                        taskDayKeys,
                      ),
                      surface: false,
                      size: actionButtonSize,
                      iconSize: actionIconSize,
                      borderRadius: 14,
                    ),
                    PopupMenuButton<_TaskSortMode>(
                      tooltip: l10n.taskSortTooltip,
                      onSelected: (mode) => ref
                          .read(selectedTaskSortProvider.notifier)
                          .state = mode,
                      color: AppTheme.menuSurfaceColor(context),
                      offset: const Offset(0, 54),
                      shape: AppTheme.popupMenuShape(context),
                      padding: EdgeInsets.zero,
                      itemBuilder: (context) => [
                        for (final mode in const <_TaskSortMode>[
                          _TaskSortMode.manual,
                          _TaskSortMode.priority,
                          _TaskSortMode.dueDate,
                        ])
                          PopupMenuItem<_TaskSortMode>(
                            value: mode,
                            padding: EdgeInsets.zero,
                            child: AppMenuOptionRow(
                              icon: _sortIcon(mode),
                              label: _sortLabel(context, mode),
                              active: mode == sortMode,
                            ),
                          ),
                      ],
                      child: SizedBox(
                        width: actionButtonSize,
                        height: actionButtonSize,
                        child: AppIconActionButton(
                          icon: Icons.sort_rounded,
                          onTap: null,
                          surface: false,
                          size: actionButtonSize,
                          iconSize: actionIconSize,
                          borderRadius: 14,
                        ),
                      ),
                    ),
                    AppIconActionButton(
                      icon: Icons.archive_outlined,
                      onTap: () => _showArchivedTasksSheet(
                        context,
                        archivedTasksAsync.asData?.value ?? const <Task>[],
                      ),
                      surface: false,
                      size: actionButtonSize,
                      iconSize: actionIconSize,
                      borderRadius: 14,
                    ),
                    AppIconActionButton(
                      icon: Icons.menu_rounded,
                      onTap: openAppShellSettingsPanel,
                      surface: false,
                      size: actionButtonSize,
                      iconSize: actionIconSize,
                      borderRadius: 14,
                    ),
                  ];

                  final resolvedActionBlock = FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        for (var index = 0;
                            index < actionButtons.length;
                            index++) ...[
                          if (index > 0) SizedBox(width: actionSpacing),
                          actionButtons[index],
                        ],
                      ],
                    ),
                  );

                  return Padding(
                    padding: padding,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: titleBlock),
                        SizedBox(width: isCompactPhone ? 8 : 12),
                        resolvedActionBlock,
                      ],
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalInset,
                  vertical: 4,
                ),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ScopeChip(
                          label: l10n.taskScopeYesterday,
                          isActive: scope == _TaskScope.day &&
                              selectedNorm ==
                                  todayNorm.subtract(const Duration(days: 1)),
                          onTap: () => _selectDateScope(
                            todayNorm.subtract(const Duration(days: 1)),
                          ),
                        ),
                        _ScopeChip(
                          label: l10n.taskScopeToday,
                          isActive: scope == _TaskScope.today,
                          onTap: () => _selectDateScope(todayNorm),
                        ),
                        _ScopeChip(
                          label: l10n.taskScopeTomorrow,
                          isActive: scope == _TaskScope.day &&
                              selectedNorm ==
                                  todayNorm.add(const Duration(days: 1)),
                          onTap: () => _selectDateScope(
                            todayNorm.add(const Duration(days: 1)),
                          ),
                        ),
                        _ScopeChip(
                          label: l10n.taskScopeWeek,
                          isActive: scope == _TaskScope.week,
                          onTap: () {
                            ref.read(selectedTaskScopeProvider.notifier).state =
                                _TaskScope.week;
                            ref.read(selectedDateProvider.notifier).state =
                                selectedNorm;
                          },
                        ),
                      ],
                    ),
                    if (scope != _TaskScope.today) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          AppIconActionButton(
                            icon: Icons.chevron_left,
                            onTap: () {
                              final current = ref.read(selectedDateProvider);
                              final next = current.subtract(
                                Duration(
                                    days: scope == _TaskScope.week ? 7 : 1),
                              );
                              if (scope == _TaskScope.week) {
                                ref.read(selectedDateProvider.notifier).state =
                                    next;
                              } else {
                                _selectDateScope(next);
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _DateNavigator(
                              label: scope == _TaskScope.week
                                  ? l10n.taskWeekOf(
                                      _formatHeaderDate(context, selectedNorm),
                                    )
                                  : _formatHeaderDate(context, selectedNorm),
                              isActive: selectedNorm == todayNorm,
                              onTap: () => _selectDateScope(todayNorm),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppIconActionButton(
                            icon: Icons.chevron_right,
                            onTap: () {
                              final current = ref.read(selectedDateProvider);
                              final next = current.add(
                                Duration(
                                    days: scope == _TaskScope.week ? 7 : 1),
                              );
                              if (scope == _TaskScope.week) {
                                ref.read(selectedDateProvider.notifier).state =
                                    next;
                              } else {
                                _selectDateScope(next);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _TaskFilterChip(
                            label: localizedText(
                              context,
                              en: 'All',
                              ar: 'الكل',
                              de: 'Alle',
                              ru: 'Все',
                            ),
                            isActive: priorityFilter == null,
                            onTap: () => ref
                                .read(
                                    selectedTaskPriorityFilterProvider.notifier)
                                .state = null,
                          ),
                          for (final priority in TaskPriority.values) ...[
                            const SizedBox(width: 8),
                            _TaskFilterChip(
                              label: _taskPriorityLabel(context, priority),
                              isActive: priorityFilter == priority,
                              color: _priorityColor(priority),
                              onTap: () => ref
                                  .read(selectedTaskPriorityFilterProvider
                                      .notifier)
                                  .state = priority,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalInset,
                  24,
                  horizontalInset,
                  12,
                ),
                child: Text(
                  localizedText(
                    context,
                    en: 'FOCUS',
                    ar: 'التركيز',
                    de: 'FOKUS',
                    ru: 'ФОКУС',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.4),
                  ),
                ),
              ),
            ),
            tasksAsync.when(
              skipLoadingOnReload: true,
              skipLoadingOnRefresh: true,
              data: (tasks) {
                final baseTasks = allActiveTasks ?? tasks;
                final visibleTasks = _sortAndFilterTasks(
                  tasks,
                  priorityFilter: priorityFilter,
                  sortMode: sortMode,
                );

                if (visibleTasks.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(48),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              size: 64,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.2),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'All clear!',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.3),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              scope == _TaskScope.today
                                  ? 'No tasks for today.'
                                  : scope == _TaskScope.week
                                      ? 'No tasks for this week.'
                                      : 'No tasks for ${_formatChipDate(context, selectedNorm).toLowerCase()}.',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.3),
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

                final dragEnabled = sortMode == _TaskSortMode.manual;
                if (scope == _TaskScope.week) {
                  return _buildWeekTaskSliver(
                    context,
                    visibleTasks,
                    baseTasks,
                    selectedNorm,
                    dragEnabled: dragEnabled,
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  sliver: _buildDayTaskSliver(
                    context,
                    visibleTasks,
                    baseTasks,
                    dragEnabled: dragEnabled,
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
        heroTag: 'tasks-add-fab',
        onPressed: () => _showAddTaskModal(context),
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 32),
      ),
    );
  }

  void _showAddTaskModal(BuildContext context) {
    final scope = ref.read(selectedTaskScopeProvider);
    final selectedDate = ref.read(selectedDateProvider);

    showDialog<void>(
      context: context,
      builder: (context) => TaskEditorDialog(
        initialDueAt: scope == _TaskScope.week
            ? null
            : DateTime(
                selectedDate.year,
                selectedDate.month,
                selectedDate.day,
              ),
        initialPlacement: scope == _TaskScope.week
            ? TaskPlacement.week
            : DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                    ) ==
                    DateTime(
                      DateTime.now().year,
                      DateTime.now().month,
                      DateTime.now().day,
                    )
                ? TaskPlacement.today
                : TaskPlacement.scheduled,
      ),
    );
  }

  Future<void> _showTaskCalendar(
    BuildContext context,
    DateTime selectedDate,
    Set<String> taskDayKeys,
  ) async {
    final pickedDate = await showDialog<DateTime>(
      context: context,
      builder: (context) => TaskCalendarDialog(
        initialDate: selectedDate,
        taskDayKeys: taskDayKeys,
      ),
    );
    if (pickedDate == null || !mounted) return;

    final normalized =
        DateTime(pickedDate.year, pickedDate.month, pickedDate.day);
    _selectDateScope(normalized);
  }

  List<Task> _sortAndFilterTasks(
    List<Task> tasks, {
    required TaskPriority? priorityFilter,
    required _TaskSortMode sortMode,
  }) {
    final filtered = priorityFilter == null
        ? List<Task>.from(tasks)
        : tasks
            .where(
              (task) => TaskPriority.fromValue(task.priority) == priorityFilter,
            )
            .toList(growable: true);

    filtered.sort((a, b) {
      final completionCompare = (a.status == 'completed' ? 1 : 0).compareTo(
        b.status == 'completed' ? 1 : 0,
      );
      if (completionCompare != 0) {
        return completionCompare;
      }

      switch (sortMode) {
        case _TaskSortMode.manual:
          return a.manualOrder.compareTo(b.manualOrder);
        case _TaskSortMode.priority:
          return _priorityRank(TaskPriority.fromValue(a.priority))
              .compareTo(_priorityRank(TaskPriority.fromValue(b.priority)));
        case _TaskSortMode.dueDate:
          final aDue = a.dueAt ?? DateTime(9999);
          final bDue = b.dueAt ?? DateTime(9999);
          return aDue.compareTo(bDue);
        case _TaskSortMode.title:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });
    return filtered;
  }

  SliverList _buildWeekTaskSliver(
    BuildContext context,
    List<Task> tasks,
    List<Task> allTasks,
    DateTime anchorDate, {
    required bool dragEnabled,
  }) {
    final weekStart =
        anchorDate.subtract(Duration(days: anchorDate.weekday - 1));
    final groups = <String, List<Task>>{};

    for (final task in tasks) {
      final dueAt = task.dueAt;
      final key = dueAt == null
          ? 'Flexible this week'
          : _formatHeaderDate(
              context,
              DateTime(dueAt.year, dueAt.month, dueAt.day),
            );
      groups.putIfAbsent(key, () => <Task>[]).add(task);
    }

    final orderedKeys = <String>[
      for (var day = 0; day < 7; day++)
        _formatHeaderDate(context, weekStart.add(Duration(days: day))),
      if (groups.containsKey('Flexible this week')) 'Flexible this week',
    ].where(groups.containsKey).toList(growable: false);

    final children = <Widget>[];
    for (final key in orderedKeys) {
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
          child: Text(
            key,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
          ),
        ),
      );
      for (final task in groups[key] ?? const <Task>[]) {
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: _buildReorderableTaskCard(
              context: context,
              task: task,
              visibleTasks: tasks,
              allTasks: allTasks,
              width: double.infinity,
              dragEnabled: dragEnabled,
            ),
          ),
        );
      }
    }

    return SliverList(delegate: SliverChildListDelegate(children));
  }

  Widget _buildDayTaskSliver(
    BuildContext context,
    List<Task> visibleTasks,
    List<Task> allTasks, {
    required bool dragEnabled,
  }) {
    if (!dragEnabled) {
      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildReorderableTaskCard(
              context: context,
              task: visibleTasks[index],
              visibleTasks: visibleTasks,
              allTasks: allTasks,
              width: double.infinity,
              dragEnabled: false,
            ),
          ),
          childCount: visibleTasks.length,
        ),
      );
    }

    final activeTasks = visibleTasks
        .where((task) => task.status != 'completed')
        .toList(growable: false);
    final completedTasks = visibleTasks
        .where((task) => task.status == 'completed')
        .toList(growable: false);

    return SliverMainAxisGroup(
      slivers: [
        SliverReorderableList(
          itemCount: activeTasks.length,
          onReorder: (oldIndex, newIndex) => _reorderDayTasks(
            oldIndex: oldIndex,
            newIndex: newIndex,
            activeVisibleTasks: activeTasks,
            allTasks: allTasks,
          ),
          proxyDecorator: (child, _, __) => Material(
            color: Colors.transparent,
            child: child,
          ),
          itemBuilder: (context, index) {
            final task = activeTasks[index];
            return Padding(
              key: ValueKey('task-reorder-item-${task.id}'),
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildTaskCard(
                context: context,
                task: task,
                visibleTasks: visibleTasks,
                allTasks: allTasks,
                width: double.infinity,
                dragHandle: ReorderableDelayedDragStartListener(
                  index: index,
                  child: _buildTaskDragHandleVisual(context, task.id),
                ),
              ),
            );
          },
        ),
        if (completedTasks.isNotEmpty)
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildTaskCard(
                  context: context,
                  task: completedTasks[index],
                  visibleTasks: visibleTasks,
                  allTasks: allTasks,
                  width: double.infinity,
                ),
              ),
              childCount: completedTasks.length,
            ),
          ),
      ],
    );
  }

  Widget _buildReorderableTaskCard({
    required BuildContext context,
    required Task task,
    required List<Task> visibleTasks,
    required List<Task> allTasks,
    required double width,
    required bool dragEnabled,
  }) {
    final canDrag = dragEnabled && task.status != 'completed';
    final reorderableVisibleTasks = visibleTasks
        .where((item) => item.status != 'completed')
        .toList(growable: false);

    if (!canDrag) {
      return _buildTaskCard(
        context: context,
        task: task,
        visibleTasks: visibleTasks,
        allTasks: allTasks,
        width: width,
      );
    }

    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != task.id,
      onAcceptWithDetails: (details) {
        _reorderTasks(
          draggedId: details.data,
          targetId: task.id,
          visibleTasks: reorderableVisibleTasks,
          allTasks: allTasks,
        );
      },
      builder: (context, candidates, rejected) {
        final isTargeted = candidates.isNotEmpty;
        return Padding(
          padding: isTargeted ? const EdgeInsets.all(2) : EdgeInsets.zero,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: isTargeted
                  ? Border.all(color: AppTheme.primary.withValues(alpha: 0.82))
                  : null,
            ),
            child: _buildTaskCard(
              context: context,
              task: task,
              visibleTasks: visibleTasks,
              allTasks: allTasks,
              width: width,
              dragging: _draggingTaskId == task.id,
              dragHandle: _buildTaskDragHandle(
                context: context,
                task: task,
                visibleTasks: visibleTasks,
                allTasks: allTasks,
                width: width,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTaskCard({
    required BuildContext context,
    required Task task,
    required List<Task> visibleTasks,
    required List<Task> allTasks,
    required double width,
    bool dragging = false,
    Widget? dragHandle,
  }) {
    final isExpanded = _expandedTaskId == task.id;
    final isCompleted = task.status == 'completed';
    final labels = decodeStoredLabels(task.category);
    final collapsedLabels = labels.take(2).toList(growable: false);
    final extraLabelCount = labels.length - collapsedLabels.length;
    final priority = TaskPriority.fromValue(task.priority);
    final priorityColor = _priorityColor(priority);
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final strongerLightTint = !AppTheme.isDark(context);
    final borderColor = isCompleted
        ? onSurface.withValues(alpha: 0.12)
        : priorityColor.withValues(alpha: strongerLightTint ? 0.31 : 0.24);
    final fillColor = isCompleted
        ? onSurface.withValues(alpha: 0.04)
        : priorityColor.withValues(
            alpha: strongerLightTint
                ? (dragging ? 0.32 : 0.23)
                : (dragging ? 0.24 : 0.18),
          );
    final dueAt = task.dueAt;
    final collapsedDueText = task.placement == TaskPlacement.week.value
        ? 'This week'
        : dueAt == null
            ? null
            : _formatTaskDueText(context, dueAt);
    final expandedDueText =
        dueAt == null ? null : _formatExpandedTaskDueText(context, dueAt);
    final resolvedCollapsedDueText =
        collapsedDueText == null || collapsedDueText.isEmpty
            ? null
            : collapsedDueText;

    return RepaintBoundary(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPressStart: (details) => _showTaskActionsSheet(
          context: context,
          globalPosition: details.globalPosition,
          task: task,
          allTasks: allTasks,
          visibleTasks: visibleTasks,
        ),
        child: SizedBox(
          key: ValueKey('task-card-border-${task.id}'),
          width: width,
          child: Stack(
            children: [
              GlassCard(
                onTap: () => _toggleTaskExpansion(task.id),
                backgroundColor: fillColor,
                borderColor: borderColor,
                padding: EdgeInsets.fromLTRB(
                  14,
                  14,
                  14,
                  dragHandle != null
                      ? (isExpanded ? 30 : 24)
                      : (isExpanded ? 14 : 12),
                ),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 90),
                  curve: Curves.easeOutCubic,
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: CustomCheckbox(
                            value: isCompleted,
                            onChanged: (value) {
                              ref.read(tasksRepositoryProvider).updateTask(
                                    task.copyWith(
                                      status: value == true
                                          ? 'completed'
                                          : 'pending',
                                    ),
                                  );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                task.title,
                                maxLines: isExpanded ? 3 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isExpanded ? 17 : 15,
                                  fontWeight: FontWeight.w700,
                                  decoration: isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: isCompleted
                                      ? onSurface.withValues(alpha: 0.3)
                                      : onSurface,
                                ),
                              ),
                              if (!isExpanded &&
                                  (collapsedLabels.isNotEmpty ||
                                      extraLabelCount > 0)) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final label in collapsedLabels)
                                      _CompactTaskPill(
                                        icon: Icons.label_outline_rounded,
                                        text: label,
                                      ),
                                    if (extraLabelCount > 0)
                                      _CompactTaskPill(
                                        icon: Icons.add_rounded,
                                        text: '+$extraLabelCount',
                                      ),
                                  ],
                                ),
                              ],
                              if (isExpanded &&
                                  (task.details?.trim().isNotEmpty == true ||
                                      task.sourceNoteId != null)) ...[
                                const SizedBox(height: 6),
                                Text(
                                  task.details?.trim().isNotEmpty == true
                                      ? task.details!
                                      : 'Source note attached',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.35,
                                    color: onSurface.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: priorityColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: priorityColor.withValues(alpha: 0.24),
                                ),
                              ),
                              child: Text(
                                _taskPriorityLabel(context, priority),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: priorityColor,
                                ),
                              ),
                            ),
                            if (!isExpanded &&
                                resolvedCollapsedDueText != null) ...[
                              const SizedBox(height: 6),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 112),
                                child: Text(
                                  resolvedCollapsedDueText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 10,
                                    height: 1.2,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        AppTheme.primary.withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: onSurface.withValues(alpha: 0.52),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (isExpanded) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final label in labels)
                            _MetaPill(
                              icon: Icons.label_outline_rounded,
                              text: label,
                            ),
                          if (expandedDueText != null &&
                              expandedDueText.isNotEmpty)
                            _MetaPill(
                              icon: Icons.schedule_rounded,
                              text: expandedDueText,
                              accent: AppTheme.primary,
                            ),
                          if (task.reminderAt != null)
                            _MetaPill(
                              icon: Icons.notifications_active_outlined,
                              text: 'Reminder ${_formatExpandedTaskDueText(
                                context,
                                task.reminderAt!,
                              )}',
                              accent: AppTheme.primary,
                            ),
                          if (task.placement == TaskPlacement.week.value)
                            const _MetaPill(
                              icon: Icons.view_week_outlined,
                              text: 'This week',
                              accent: AppTheme.primary,
                            ),
                          if (isCompleted)
                            _MetaPill(
                              icon: Icons.check_rounded,
                              text: 'Done',
                              accent: onSurface.withValues(alpha: 0.58),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _buildExpandedTaskSource(context, task),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _showReschedulePopup(task),
                              icon:
                                  const Icon(Icons.schedule_rounded, size: 16),
                              label: const Text('Reschedule'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () =>
                                  _showEditTaskDialog(context, task),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.black,
                              ),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Edit details'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                  ),
                ),
              ),
              if (dragHandle != null)
                Positioned(
                  bottom: 3,
                  left: 0,
                  right: 0,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: dragHandle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpandedTaskSource(BuildContext context, Task task) {
    final details = task.details?.trim();
    if (task.sourceNoteId == null) {
      return _TaskNotePanel(
        key: ValueKey('task-note-panel-${task.id}'),
        heading: 'TASK NOTE',
        title: details?.isNotEmpty == true ? 'Tap to edit task note' : null,
        body: details?.isNotEmpty == true
            ? details!
            : 'No extra note is attached to this task yet.',
        helperText: 'Tap to add or edit the task note',
        onTap: () => _showEditTaskDialog(context, task),
      );
    }

    final notesRepo = ref.read(notesRepositoryProvider);
    return FutureBuilder<Note?>(
      future: notesRepo.getNoteById(task.sourceNoteId!),
      builder: (context, snapshot) {
        final note = snapshot.data;
        return _TaskNotePanel(
          key: ValueKey('source-note-panel-${task.id}'),
          heading: 'SOURCE NOTE',
          title: note?.title,
          body: note == null
              ? 'Source note could not be loaded.'
              : note.originalText.trim().isEmpty
                  ? 'No note text available.'
                  : note.originalText.trim(),
          helperText:
              note == null ? null : 'Tap to open and edit the source note',
          onTap: note == null
              ? null
              : () => _openSourceNoteFromTask(context, note.id),
        );
      },
    );
  }

  Future<void> _showEditTaskDialog(BuildContext context, Task task) async {
    await showDialog<void>(
      context: context,
      builder: (context) => TaskEditorDialog(task: task),
    );
  }

  Future<void> _openSourceNoteFromTask(
    BuildContext context,
    int noteId,
  ) async {
    final notesRepo = ref.read(notesRepositoryProvider);
    final sourceNote = await notesRepo.getNoteById(noteId);
    if (sourceNote == null || !mounted || !context.mounted) return;

    final attachments = await notesRepo.getAttachmentsForNote(noteId);
    if (!mounted || !context.mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => NoteEditorDialog(
        note: sourceNote,
        initialAttachments: attachments,
      ),
    );
  }

  void _toggleTaskExpansion(int taskId) {
    setState(() {
      _expandedTaskId = _expandedTaskId == taskId ? null : taskId;
    });
  }

  Widget _buildTaskDragHandle({
    required BuildContext context,
    required Task task,
    required List<Task> visibleTasks,
    required List<Task> allTasks,
    required double width,
  }) {
    return LongPressDraggable<int>(
      data: task.id,
      delay: const Duration(milliseconds: 120),
      hapticFeedbackOnStart: true,
      maxSimultaneousDrags: 1,
      onDragStarted: () => setState(() {
        _draggingTaskId = task.id;
        _expandedTaskId = null;
      }),
      onDragCompleted: () => setState(() => _draggingTaskId = null),
      onDraggableCanceled: (_, __) => setState(() => _draggingTaskId = null),
      onDragEnd: (_) => setState(() => _draggingTaskId = null),
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: width,
          child: _buildTaskCard(
            context: context,
            task: task,
            visibleTasks: visibleTasks,
            allTasks: allTasks,
            width: width,
            dragging: true,
          ),
        ),
      ),
      child: Container(
        child: _buildTaskDragHandleVisual(context, task.id),
      ),
    );
  }

  Widget _buildTaskDragHandleVisual(BuildContext context, int taskId) {
    return Container(
      key: ValueKey('task-drag-handle-$taskId'),
      width: 64,
      height: 24,
      alignment: Alignment.center,
      color: Colors.transparent,
      child: Container(
        width: 22,
        height: 4,
        decoration: BoxDecoration(
          color: AppTheme.mutedTextColor(context, opacity: 0.42),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }

  Future<void> _reorderTasks({
    required int draggedId,
    required int targetId,
    required List<Task> visibleTasks,
    required List<Task> allTasks,
  }) async {
    final visibleIds =
        visibleTasks.map((task) => task.id).toList(growable: true);
    final fromIndex = visibleIds.indexOf(draggedId);
    final toIndex = visibleIds.indexOf(targetId);
    if (fromIndex == -1 || toIndex == -1 || fromIndex == toIndex) {
      return;
    }

    final movedId = visibleIds.removeAt(fromIndex);
    visibleIds.insert(toIndex, movedId);

    final reorderedIds = <int>[];
    var visibleIndex = 0;
    for (final task in allTasks) {
      if (visibleTasks.any((item) => item.id == task.id)) {
        reorderedIds.add(visibleIds[visibleIndex]);
        visibleIndex += 1;
      } else {
        reorderedIds.add(task.id);
      }
    }

    await ref.read(tasksRepositoryProvider).replaceManualOrder(reorderedIds);
    ref.read(selectedTaskSortProvider.notifier).state = _TaskSortMode.manual;
  }

  Future<void> _reorderDayTasks({
    required int oldIndex,
    required int newIndex,
    required List<Task> activeVisibleTasks,
    required List<Task> allTasks,
  }) async {
    if (activeVisibleTasks.length < 2) return;

    var resolvedNewIndex = newIndex;
    if (resolvedNewIndex > oldIndex) {
      resolvedNewIndex -= 1;
    }
    resolvedNewIndex = resolvedNewIndex.clamp(0, activeVisibleTasks.length - 1);
    if (oldIndex == resolvedNewIndex) return;

    final reorderedActiveIds =
        activeVisibleTasks.map((task) => task.id).toList(growable: true);
    final movedId = reorderedActiveIds.removeAt(oldIndex);
    reorderedActiveIds.insert(resolvedNewIndex, movedId);

    final activeIdSet = activeVisibleTasks.map((task) => task.id).toSet();
    final rebuiltOrder = <int>[];
    var activeIndex = 0;
    for (final task in allTasks) {
      if (activeIdSet.contains(task.id)) {
        rebuiltOrder.add(reorderedActiveIds[activeIndex]);
        activeIndex += 1;
      } else {
        rebuiltOrder.add(task.id);
      }
    }

    await ref.read(tasksRepositoryProvider).replaceManualOrder(rebuiltOrder);
    ref.read(selectedTaskSortProvider.notifier).state = _TaskSortMode.manual;
  }

  void _selectDateScope(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    ref.read(selectedDateProvider.notifier).state = normalized;
    ref.read(selectedTaskScopeProvider.notifier).state =
        normalized == today ? _TaskScope.today : _TaskScope.day;
  }

  Future<void> _showRemainingSummary(int remainingCount, int totalCount) async {
    final message = totalCount == 0
        ? 'Nothing to finish right now'
        : remainingCount == 1
            ? '1 still to finish'
            : '$remainingCount still to finish';

    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 110),
        backgroundColor: AppTheme.panelSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ),
    );
  }

  Future<void> _showReschedulePopup(Task task) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        Future<void> runAction(Future<void> Function() action) async {
          Navigator.of(dialogContext).pop();
          await action();
        }

        return Dialog(
          backgroundColor: AppTheme.panelSurfaceColor(context),
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizedText(
                    context,
                    en: 'Reschedule task',
                    ar: 'إعادة جدولة المهمة',
                    de: 'Aufgabe verschieben',
                    ru: 'Перенести задачу',
                  ),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.mutedTextColor(context, opacity: 0.76),
                      ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _RescheduleOptionChip(
                      label: appL10n(context).taskScopeToday,
                      icon: Icons.wb_sunny_outlined,
                      onTap: () => runAction(
                        () => _moveTaskToRelativeDay(task, 0),
                      ),
                    ),
                    _RescheduleOptionChip(
                      label: appL10n(context).taskScopeTomorrow,
                      icon: Icons.north_east_rounded,
                      onTap: () => runAction(
                        () => _moveTaskToRelativeDay(task, 1),
                      ),
                    ),
                    _RescheduleOptionChip(
                      label: localizedText(
                        context,
                        en: 'This week',
                        ar: 'هذا الأسبوع',
                        de: 'Diese Woche',
                        ru: 'На этой неделе',
                      ),
                      icon: Icons.view_week_outlined,
                      onTap: () => runAction(
                        () => _moveTaskToWeek(task),
                      ),
                    ),
                    _RescheduleOptionChip(
                      label: localizedText(
                        context,
                        en: 'Specific day',
                        ar: 'يوم محدد',
                        de: 'Bestimmter Tag',
                        ru: 'Определенный день',
                      ),
                      icon: Icons.calendar_today_outlined,
                      onTap: () => runAction(
                        () => _pickSpecificTaskDay(task),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(appL10n(context).commonCancel),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickSpecificTaskDay(Task task) async {
    final initialDate = task.dueAt ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted) return;

    final normalized = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
    );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    await ref.read(tasksRepositoryProvider).rescheduleTask(
          task.id,
          dueAt: normalized,
          placement: normalized == today
              ? TaskPlacement.today
              : TaskPlacement.scheduled,
        );

    if (!mounted) return;
    _selectDateScope(normalized);
  }

  Future<void> _showTaskActionsSheet({
    required BuildContext context,
    required Offset globalPosition,
    required Task task,
    required List<Task> allTasks,
    required List<Task> visibleTasks,
  }) async {
    HapticFeedback.mediumImpact();

    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlayBox == null) return;

    final localPosition = overlayBox.globalToLocal(globalPosition);
    const menuWidth = 304.0;
    final showManualMoveOptions =
        ref.read(selectedTaskSortProvider) == _TaskSortMode.manual;
    final actionCount = 8 + (showManualMoveOptions ? 2 : 0);
    final estimatedHeight =
        (98.0 + (actionCount * 52.0)).clamp(220.0, 420.0).toDouble();
    final maxLeft = overlayBox.size.width - menuWidth - 12;
    final left =
        (localPosition.dx - (menuWidth / 2)).clamp(12.0, maxLeft).toDouble();
    final spaceBelow = overlayBox.size.height - localPosition.dy - 12;
    final top = spaceBelow >= estimatedHeight
        ? (localPosition.dy + 12)
        : (localPosition.dy - estimatedHeight - 12)
            .clamp(12.0, overlayBox.size.height - estimatedHeight - 12)
            .toDouble();

    await showGeneralDialog<void>(
      context: context,
      barrierLabel: localizedText(
        context,
        en: 'Task actions',
        ar: 'إجراءات المهمة',
        de: 'Aufgabenaktionen',
        ru: 'Действия задачи',
      ),
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      pageBuilder: (dialogContext, _, __) {
        Future<void> runAction(Future<void> Function() action) async {
          Navigator.of(dialogContext).pop();
          await action();
        }

        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => Navigator.of(dialogContext).pop(),
                ),
              ),
              Positioned(
                left: left,
                top: top,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: menuWidth,
                    maxHeight: overlayBox.size.height - 24,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppTheme.panelSurfaceColor(context),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: AppTheme.borderColorFor(context, opacity: 0.9),
                      ),
                      boxShadow: AppTheme.panelShadow(context),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                            child: Text(
                              task.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Divider(
                            height: 1,
                            color: AppTheme.borderColorFor(
                              context,
                              opacity: 0.78,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Flexible(
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _TaskMenuSectionLabel(
                                    label: localizedText(
                                      context,
                                      en: 'TASK',
                                      ar: 'المهمة',
                                      de: 'AUFGABE',
                                      ru: 'ЗАДАЧА',
                                    ),
                                  ),
                                  _TaskActionTile(
                                    icon: Icons.open_in_full_rounded,
                                    label: localizedText(
                                      context,
                                      en: 'Open details',
                                      ar: 'فتح التفاصيل',
                                      de: 'Details öffnen',
                                      ru: 'Открыть детали',
                                    ),
                                    onTap: () => runAction(
                                      () => _handleTaskMenuAction(
                                        context,
                                        task,
                                        _TaskMenuAction.openDetails,
                                      ),
                                    ),
                                  ),
                                  _TaskActionTile(
                                    icon: Icons.edit_outlined,
                                    label: localizedText(
                                      context,
                                      en: 'Edit task',
                                      ar: 'تعديل المهمة',
                                      de: 'Aufgabe bearbeiten',
                                      ru: 'Изменить задачу',
                                    ),
                                    onTap: () => runAction(
                                      () => _handleTaskMenuAction(
                                        context,
                                        task,
                                        _TaskMenuAction.edit,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  _TaskMenuSectionLabel(
                                    label: localizedText(
                                      context,
                                      en: 'Move to',
                                      ar: 'تحريك إلى',
                                      de: 'Verschieben nach',
                                      ru: 'Переместить в',
                                    ),
                                  ),
                                  _TaskActionTile(
                                    icon: Icons.history_toggle_off_rounded,
                                    label: appL10n(context).taskScopeYesterday,
                                    onTap: () => runAction(
                                      () => _handleTaskMenuAction(
                                        context,
                                        task,
                                        _TaskMenuAction.moveYesterday,
                                      ),
                                    ),
                                  ),
                                  _TaskActionTile(
                                    icon: Icons.wb_sunny_outlined,
                                    label: appL10n(context).taskScopeToday,
                                    onTap: () => runAction(
                                      () => _handleTaskMenuAction(
                                        context,
                                        task,
                                        _TaskMenuAction.moveToday,
                                      ),
                                    ),
                                  ),
                                  _TaskActionTile(
                                    icon: Icons.north_east_rounded,
                                    label: appL10n(context).taskScopeTomorrow,
                                    onTap: () => runAction(
                                      () => _handleTaskMenuAction(
                                        context,
                                        task,
                                        _TaskMenuAction.moveTomorrow,
                                      ),
                                    ),
                                  ),
                                  _TaskActionTile(
                                    icon: Icons.view_week_outlined,
                                    label: localizedText(
                                      context,
                                      en: 'This week',
                                      ar: 'هذا الأسبوع',
                                      de: 'Diese Woche',
                                      ru: 'На этой неделе',
                                    ),
                                    onTap: () => runAction(
                                      () => _handleTaskMenuAction(
                                        context,
                                        task,
                                        _TaskMenuAction.moveWeek,
                                      ),
                                    ),
                                  ),
                                  if (showManualMoveOptions) ...[
                                    _TaskActionTile(
                                      icon: Icons.vertical_align_top_rounded,
                                      label: localizedText(
                                        context,
                                        en: 'Move to top',
                                        ar: 'تحريك إلى الأعلى',
                                        de: 'Nach oben verschieben',
                                        ru: 'Переместить вверх',
                                      ),
                                      onTap: () => runAction(
                                        () => _handleTaskMenuAction(
                                          context,
                                          task,
                                          _TaskMenuAction.moveTop,
                                          allTasks: allTasks,
                                          visibleTasks: visibleTasks,
                                        ),
                                      ),
                                    ),
                                    _TaskActionTile(
                                      icon: Icons.vertical_align_bottom_rounded,
                                      label: localizedText(
                                        context,
                                        en: 'Move to bottom',
                                        ar: 'تحريك إلى الأسفل',
                                        de: 'Nach unten verschieben',
                                        ru: 'Переместить вниз',
                                      ),
                                      onTap: () => runAction(
                                        () => _handleTaskMenuAction(
                                          context,
                                          task,
                                          _TaskMenuAction.moveBottom,
                                          allTasks: allTasks,
                                          visibleTasks: visibleTasks,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  _TaskMenuSectionLabel(
                                    label: localizedText(
                                      context,
                                      en: 'MANAGE',
                                      ar: 'إدارة',
                                      de: 'VERWALTEN',
                                      ru: 'УПРАВЛЕНИЕ',
                                    ),
                                  ),
                                  _TaskActionTile(
                                    icon: Icons.archive_outlined,
                                    label: localizedText(
                                      context,
                                      en: 'Archive',
                                      ar: 'أرشفة',
                                      de: 'Archivieren',
                                      ru: 'Архивировать',
                                    ),
                                    onTap: () => runAction(
                                      () => _handleTaskMenuAction(
                                        context,
                                        task,
                                        _TaskMenuAction.archive,
                                      ),
                                    ),
                                  ),
                                  _TaskActionTile(
                                    icon: Icons.delete_outline_rounded,
                                    label: localizedText(
                                      context,
                                      en: 'Delete',
                                      ar: 'حذف',
                                      de: 'Löschen',
                                      ru: 'Удалить',
                                    ),
                                    destructive: true,
                                    onTap: () => runAction(
                                      () => _handleTaskMenuAction(
                                        context,
                                        task,
                                        _TaskMenuAction.delete,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleTaskMenuAction(
    BuildContext context,
    Task task,
    _TaskMenuAction action, {
    List<Task>? allTasks,
    List<Task>? visibleTasks,
  }) async {
    switch (action) {
      case _TaskMenuAction.moveYesterday:
        await _moveTaskToRelativeDay(task, -1);
        return;
      case _TaskMenuAction.moveToday:
        await _moveTaskToRelativeDay(task, 0);
        return;
      case _TaskMenuAction.moveTomorrow:
        await _moveTaskToRelativeDay(task, 1);
        return;
      case _TaskMenuAction.moveWeek:
        await _moveTaskToWeek(task);
        return;
      case _TaskMenuAction.moveTop:
        if (allTasks == null || visibleTasks == null) return;
        await _moveTaskInManualOrder(
          task: task,
          allTasks: allTasks,
          visibleTasks: visibleTasks,
          moveToTop: true,
        );
        return;
      case _TaskMenuAction.moveBottom:
        if (allTasks == null || visibleTasks == null) return;
        await _moveTaskInManualOrder(
          task: task,
          allTasks: allTasks,
          visibleTasks: visibleTasks,
          moveToTop: false,
        );
        return;
      case _TaskMenuAction.openDetails:
        await _showTaskDetails(context, task);
        return;
      case _TaskMenuAction.edit:
        await showDialog<void>(
          context: context,
          builder: (context) => TaskEditorDialog(task: task),
        );
        return;
      case _TaskMenuAction.archive:
        await ref.read(tasksRepositoryProvider).archiveTask(task.id);
        return;
      case _TaskMenuAction.delete:
        await ref.read(tasksRepositoryProvider).deleteTask(task.id);
        if (!mounted) return;
        AppTopNotification.show(
          context,
          message: localizedText(
            context,
            en: 'Task "${task.title}" deleted',
            ar: 'تم حذف المهمة "${task.title}"',
            de: 'Aufgabe "${task.title}" gelöscht',
            ru: 'Задача "${task.title}" удалена',
          ),
          tone: AppTopNotificationTone.info,
        );
        return;
    }
  }

  Future<void> _moveTaskToRelativeDay(Task task, int offsetDays) async {
    final now = DateTime.now();
    final target =
        DateTime(now.year, now.month, now.day).add(Duration(days: offsetDays));
    await ref.read(tasksRepositoryProvider).rescheduleTask(
          task.id,
          dueAt: target,
          placement:
              offsetDays == 0 ? TaskPlacement.today : TaskPlacement.scheduled,
        );
  }

  Future<void> _moveTaskToWeek(Task task) async {
    await ref.read(tasksRepositoryProvider).rescheduleTask(
          task.id,
          dueAt: null,
          placement: TaskPlacement.week,
        );
  }

  Future<void> _moveTaskInManualOrder({
    required Task task,
    required List<Task> allTasks,
    required List<Task> visibleTasks,
    required bool moveToTop,
  }) async {
    final visibleIds = visibleTasks.map((item) => item.id).toSet();
    final updatedSection = visibleTasks.map((item) => item.id).toList();

    updatedSection.remove(task.id);
    if (moveToTop) {
      updatedSection.insert(0, task.id);
    } else {
      updatedSection.add(task.id);
    }

    final currentOrder = allTasks.map((item) => item.id).toList();
    final rebuiltOrder = <int>[];
    var inserted = false;

    for (final id in currentOrder) {
      if (visibleIds.contains(id)) {
        if (!inserted) {
          rebuiltOrder.addAll(updatedSection);
          inserted = true;
        }
      } else {
        rebuiltOrder.add(id);
      }
    }

    if (!inserted) {
      rebuiltOrder.addAll(updatedSection);
    }

    await ref.read(tasksRepositoryProvider).replaceManualOrder(rebuiltOrder);
    _showSnack(
      moveToTop
          ? localizedText(
              context,
              en: 'Task moved to the top.',
              ar: 'تم تحريك المهمة إلى الأعلى.',
              de: 'Aufgabe nach oben verschoben.',
              ru: 'Задача перемещена вверх.',
            )
          : localizedText(
              context,
              en: 'Task moved to the bottom.',
              ar: 'تم تحريك المهمة إلى الأسفل.',
              de: 'Aufgabe nach unten verschoben.',
              ru: 'Задача перемещена вниз.',
            ),
    );
  }

  Future<void> _showTaskDetails(BuildContext context, Task task) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.sheetSurfaceColor(context),
      shape: AppTheme.bottomSheetShape(),
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.9,
        child: TaskDetailSheet(task: task),
      ),
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppTopNotification.show(
      context,
      message: message,
    );
  }

  Future<void> _showArchivedTasksSheet(
    BuildContext context,
    List<Task> archivedTasks,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: localizedText(
          context,
          en: 'Archived Tasks',
          ar: 'المهام المؤرشفة',
          de: 'Archivierte Aufgaben',
          ru: 'Архивированные задачи',
        ),
        icon: Icons.archive_outlined,
        maxWidth: 560,
        maxHeight: 560,
        bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: archivedTasks.isEmpty
            ? Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: Text(
                    localizedText(
                      context,
                      en: 'No archived tasks yet.',
                      ar: 'لا توجد مهام مؤرشفة بعد.',
                      de: 'Noch keine archivierten Aufgaben.',
                      ru: 'Пока нет архивированных задач.',
                    ),
                  ),
                ),
              )
            : ListView.separated(
                shrinkWrap: true,
                itemCount: archivedTasks.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final task = archivedTasks[index];
                  final priorityColor =
                      _priorityColor(TaskPriority.fromValue(task.priority));
                  return Container(
                    decoration: BoxDecoration(
                      color: AppTheme.softSurfaceColor(context),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: priorityColor.withValues(alpha: 0.22),
                      ),
                    ),
                    child: ListTile(
                      title: Text(task.title),
                      subtitle: task.archivedAt == null
                          ? null
                          : Text(
                              localizedText(
                                context,
                                en:
                                    'Archived ${_formatChipDate(context, task.archivedAt!)}',
                                ar:
                                    'أُرشفت ${_formatChipDate(context, task.archivedAt!)}',
                                de:
                                    'Archiviert ${_formatChipDate(context, task.archivedAt!)}',
                                ru:
                                    'Архивировано ${_formatChipDate(context, task.archivedAt!)}',
                              ),
                            ),
                      trailing: TextButton(
                        onPressed: () async {
                          await ref.read(tasksRepositoryProvider).restoreTask(
                                task.id,
                              );
                          if (!dialogContext.mounted) return;
                          Navigator.of(dialogContext).pop();
                        },
                        child: Text(
                          localizedText(
                            context,
                            en: 'Restore',
                            ar: 'استعادة',
                            de: 'Wiederherstellen',
                            ru: 'Восстановить',
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  int _priorityRank(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.mustDo:
        return 0;
      case TaskPriority.important:
        return 1;
      case TaskPriority.wantToDo:
        return 2;
      case TaskPriority.lowPriority:
        return 3;
    }
  }

String _sortLabel(BuildContext context, _TaskSortMode mode) {
    final l10n = appL10n(context);
    switch (mode) {
      case _TaskSortMode.manual:
        return l10n.taskSortCustom;
      case _TaskSortMode.priority:
        return l10n.taskSortPriority;
      case _TaskSortMode.dueDate:
        return l10n.taskSortTime;
      case _TaskSortMode.title:
        return l10n.taskSortTitle;
    }
}

String _taskPriorityLabel(BuildContext context, TaskPriority priority) {
  switch (priority) {
    case TaskPriority.mustDo:
      return localizedText(
        context,
        en: 'Must Do',
        ar: 'ضروري',
        de: 'Muss',
        ru: 'Срочно',
      );
    case TaskPriority.important:
      return localizedText(
        context,
        en: 'Important',
        ar: 'مهم',
        de: 'Wichtig',
        ru: 'Важно',
      );
    case TaskPriority.wantToDo:
      return localizedText(
        context,
        en: 'Want To Do',
        ar: 'أريده',
        de: 'Will ich',
        ru: 'Хочу',
      );
    case TaskPriority.lowPriority:
      return localizedText(
        context,
        en: 'Low Priority',
        ar: 'منخفض',
        de: 'Niedrig',
        ru: 'Низкий',
      );
  }
}

IconData _sortIcon(_TaskSortMode mode) {
    switch (mode) {
      case _TaskSortMode.manual:
        return Icons.drag_indicator_rounded;
      case _TaskSortMode.priority:
        return Icons.flag_rounded;
      case _TaskSortMode.dueDate:
        return Icons.schedule_rounded;
      case _TaskSortMode.title:
        return Icons.sort_by_alpha_rounded;
    }
  }

  static Color _priorityColor(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.mustDo:
        return Colors.redAccent;
      case TaskPriority.important:
        return Colors.orangeAccent;
      case TaskPriority.wantToDo:
        return Colors.blueAccent;
      case TaskPriority.lowPriority:
        return Colors.grey;
    }
  }

  String _formatHeaderDate(BuildContext context, DateTime date) {
    return DateFormat(
      'EEE, MMM d',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(date);
  }

  String _formatChipDate(BuildContext context, DateTime date) {
    final l10n = appL10n(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final tomorrow = today.add(const Duration(days: 1));
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized == yesterday) return l10n.taskScopeYesterday;
    if (normalized == today) return l10n.taskScopeToday;
    if (normalized == tomorrow) return l10n.taskScopeTomorrow;
    return DateFormat(
      'MMM d',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(date);
  }

  String _formatTaskDueText(BuildContext context, DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final normalized = DateTime(date.year, date.month, date.day);
    final hasTime = date.hour != 0 || date.minute != 0;
    if (normalized == today) {
      if (!hasTime) return '';
      return TimeOfDay.fromDateTime(date).format(context);
    }

    final base = _formatChipDate(context, date);
    if (!hasTime) {
      return base;
    }
    return '$base ${TimeOfDay.fromDateTime(date).format(context)}';
  }

String _formatExpandedTaskDueText(BuildContext context, DateTime date) {
    final compact = _formatTaskDueText(context, date);
    if (compact.isNotEmpty) return compact;
    return _formatChipDate(context, date);
  }
}

class _InlineHeaderCount extends StatelessWidget {
  const _InlineHeaderCount({
    required this.current,
    required this.total,
    this.fontSize = 16,
    this.onTap,
  });

  final int current;
  final int total;
  final double fontSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = '$current/$total';
    final titleColor = Theme.of(context).colorScheme.onSurface;
    final countText = Text(
      text,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        color: titleColor,
        letterSpacing: -0.1,
      ),
    );

    if (onTap == null) {
      return countText;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: countText,
      ),
    );
  }
}

class _DateNavigator extends StatelessWidget {
  const _DateNavigator({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: isActive
              ? AppTheme.primary.withValues(alpha: 0.12)
              : Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: isActive
                ? AppTheme.primary.withValues(alpha: 0.24)
                : Theme.of(context).colorScheme.outline.withValues(alpha: 0.16),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color:
                isActive ? AppTheme.primary : onSurface.withValues(alpha: 0.72),
          ),
        ),
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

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
                : Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.62),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _TaskFilterChip extends StatelessWidget {
  const _TaskFilterChip({
    required this.label,
    required this.isActive,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppTheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: isActive
              ? accent.withValues(alpha: 0.14)
              : Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: isActive
                ? accent.withValues(alpha: 0.34)
                : Theme.of(context).colorScheme.outline.withValues(alpha: 0.16),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive
                ? accent
                : Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.66),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _TaskActionTile extends StatelessWidget {
  const _TaskActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? Colors.redAccent : null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskMenuSectionLabel extends StatelessWidget {
  const _TaskMenuSectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: AppTheme.mutedTextColor(context, opacity: 0.7),
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
        ),
      ),
    );
  }
}

class _TaskNotePanel extends StatelessWidget {
  const _TaskNotePanel({
    super.key,
    required this.heading,
    required this.body,
    this.title,
    this.helperText,
    this.onTap,
  });

  final String heading;
  final String body;
  final String? title;
  final String? helperText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppTheme.borderColorFor(context, opacity: 0.82),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      heading,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: AppTheme.mutedTextColor(context, opacity: 0.76),
                      ),
                    ),
                  ),
                  if (onTap != null)
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 16,
                      color: AppTheme.mutedTextColor(context, opacity: 0.62),
                    ),
                ],
              ),
              if (title?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 8),
                Text(
                  title!.trim(),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.45,
                ),
              ),
              if (helperText?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 10),
                Text(
                  helperText!.trim(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.mutedTextColor(context, opacity: 0.72),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RescheduleOptionChip extends StatelessWidget {
  const _RescheduleOptionChip({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(
              color:
                  Theme.of(context).colorScheme.outline.withValues(alpha: 0.16),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: AppTheme.primary),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactTaskPill extends StatelessWidget {
  const _CompactTaskPill({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final resolvedAccent =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.68);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: resolvedAccent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: resolvedAccent.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: resolvedAccent),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 112),
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: resolvedAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.text,
    this.accent,
  });

  final IconData icon;
  final String text;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final resolvedAccent = accent ??
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: resolvedAccent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: resolvedAccent.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: resolvedAccent),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: resolvedAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
