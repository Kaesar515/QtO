import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/domain/routine_schedule.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/custom_checkbox.dart';
import 'package:mind_flow/ui/components/glass_card.dart';
import 'package:mind_flow/ui/widgets/routine_editor_dialog.dart';

final selectedRoutineDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

final activeRoutinesProvider = StreamProvider.autoDispose<List<RoutineItem>>((ref) {
  return ref.watch(routinesRepositoryProvider).watchAllActiveRoutines();
});

final archivedRoutinesProvider =
    StreamProvider.autoDispose<List<RoutineItem>>((ref) {
  return ref.watch(routinesRepositoryProvider).watchArchivedRoutines();
});

final selectedRoutineLogsProvider =
    StreamProvider.autoDispose<List<RoutineLog>>((ref) {
  final selectedDate = ref.watch(selectedRoutineDateProvider);
  return ref.watch(routinesRepositoryProvider).watchLogsForDay(selectedDate);
});

class RoutineScreen extends ConsumerWidget {
  const RoutineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routinesAsync = ref.watch(activeRoutinesProvider);
    final archivedAsync = ref.watch(archivedRoutinesProvider);
    final logsAsync = ref.watch(selectedRoutineLogsProvider);
    final selectedDate = normalizeRoutineDate(ref.watch(selectedRoutineDateProvider));
    final today = normalizeRoutineDate(DateTime.now());

    final selectedDateLabel =
        '${_weekdayName(selectedDate.weekday)}, ${_monthName(selectedDate.month)} ${selectedDate.day}';

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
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
                          selectedDateLabel,
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        _RoutineCompletionBubble(
                          routinesAsync: routinesAsync,
                          logsAsync: logsAsync,
                          selectedDate: selectedDate,
                        ),
                        const SizedBox(width: 12),
                        _CircleIconButton(
                          icon: Icons.archive_outlined,
                          onTap: () => _showArchivedRoutinesSheet(
                            context,
                            ref,
                            archivedAsync.asData?.value ?? const <RoutineItem>[],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _CircleIconButton(
                          icon: Icons.menu,
                          onTap: () => Scaffold.of(context).openEndDrawer(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Row(
                  children: [
                    _CircleIconButton(
                      icon: Icons.chevron_left,
                      onTap: () {
                        ref.read(selectedRoutineDateProvider.notifier).state =
                            selectedDate.subtract(const Duration(days: 1));
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DateNavigator(
                        label: selectedDate == today ? 'Today' : selectedDateLabel,
                        isActive: selectedDate == today,
                        onTap: () {
                          ref.read(selectedRoutineDateProvider.notifier).state = today;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CircleIconButton(
                      icon: Icons.chevron_right,
                      onTap: () {
                        ref.read(selectedRoutineDateProvider.notifier).state =
                            selectedDate.add(const Duration(days: 1));
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 12, 24, 12),
                child: _SectionLabel(label: 'ROUTINE CHECKLIST'),
              ),
            ),
            routinesAsync.when(
              data: (routines) => logsAsync.when(
                data: (selectedLogs) {
                    if (routines.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(48),
                          child: Center(
                            child: Text(
                              'No active routines yet. Create one below.',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final selectedCompletedIds = selectedLogs
                        .where((log) => log.completed)
                        .map((log) => log.routineItemId)
                        .toSet();

                    final entries = routines
                        .map(
                          (routine) => _RoutineListEntry.fromData(
                            routine: routine,
                            selectedDate: selectedDate,
                            completedOnSelectedDate:
                                selectedCompletedIds.contains(routine.id),
                          ),
                        )
                        .toList(growable: false);

                    return SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      sliver: SliverReorderableList(
                        itemCount: entries.length,
                        onReorder: (oldIndex, newIndex) => _reorderRoutines(
                          ref,
                          entries,
                          oldIndex,
                          newIndex,
                        ),
                        proxyDecorator: (child, _, __) => Material(
                          color: Colors.transparent,
                          child: child,
                        ),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return Padding(
                            key: ValueKey('routine-reorder-item-${entry.routine.id}'),
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _RoutineCard(
                              entry: entry,
                              onToggle: entry.isScheduledOnSelectedDate
                                  ? (value) => ref
                                      .read(routinesRepositoryProvider)
                                      .toggleRoutineCompletion(
                                        entry.routine.id,
                                        selectedDate,
                                        value,
                                      )
                                  : null,
                              onEdit: () =>
                                  _showRoutineEditor(context, routine: entry.routine),
                              onLongPress: (position) => _showRoutineActionsSheet(
                                context,
                                ref,
                                routine: entry.routine,
                                globalPosition: position,
                              ),
                              dragHandle: ReorderableDelayedDragStartListener(
                                index: index,
                                child: _buildRoutineDragHandleVisual(
                                  context,
                                  entry.routine.id,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                loading: () => const SliverFillRemaining(
                  child: Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  ),
                ),
                error: (e, __) => SliverFillRemaining(
                  child: Center(child: Text('Error loading routine logs: $e')),
                ),
              ),
              loading: () => const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              error: (e, __) => SliverFillRemaining(
                child: Center(child: Text('Error loading routines: $e')),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'routine-add-fab',
        onPressed: () => _showRoutineEditor(context),
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 32),
      ),
    );
  }

  void _showRoutineEditor(BuildContext context, {RoutineItem? routine}) {
    showDialog<void>(
      context: context,
      builder: (context) => RoutineEditorDialog(routine: routine),
    );
  }

  Future<void> _showRoutineActionsSheet(
    BuildContext context,
    WidgetRef ref, {
    required RoutineItem routine,
    required Offset globalPosition,
  }) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) {
      return;
    }

    final localPosition = overlay.globalToLocal(globalPosition);
    const menuWidth = 280.0;
    const estimatedHeight = 196.0;
    final maxLeft = overlay.size.width - menuWidth - 12;
    final left = localPosition.dx.clamp(12.0, maxLeft);
    final maxTop = overlay.size.height - estimatedHeight - 12;
    final top = localPosition.dy.clamp(12.0, maxTop);

    await showGeneralDialog<void>(
      context: context,
      barrierLabel: 'Routine actions',
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.2),
      pageBuilder: (_, __, ___) {
        Future<void> runAction(Future<void> Function() action) async {
          Navigator.of(context, rootNavigator: true).pop();
          await action();
        }

        return Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              width: menuWidth,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.panelSurfaceColor(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppTheme.borderColorFor(context, opacity: 0.92),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 18,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RoutineActionTile(
                        icon: Icons.edit_outlined,
                        label: 'Edit routine',
                        onTap: () => runAction(() async {
                          _showRoutineEditor(context, routine: routine);
                        }),
                      ),
                      _RoutineActionTile(
                        icon: Icons.archive_outlined,
                        label: 'Archive routine',
                        onTap: () => runAction(() async {
                          await ref.read(routinesRepositoryProvider).archiveRoutine(routine.id);
                        }),
                      ),
                      _RoutineActionTile(
                        icon: Icons.delete_outline_rounded,
                        label: 'Delete routine',
                        destructive: true,
                        onTap: () => runAction(() async {
                          await ref.read(routinesRepositoryProvider).deleteRoutine(routine.id);
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Future<void> _showArchivedRoutinesSheet(
    BuildContext context,
    WidgetRef ref,
    List<RoutineItem> archived,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Archived routines',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 14),
              if (archived.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 18),
                  child: Text('No archived routines yet.'),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: archived.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final routine = archived[index];
                      return Container(
                        decoration: BoxDecoration(
                          color: AppTheme.softSurfaceColor(context),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppTheme.borderColorFor(context, opacity: 0.6),
                          ),
                        ),
                        child: ListTile(
                          title: Text(routine.title),
                          subtitle: Text(formatRoutineScheduleSummary(routine)),
                          trailing: Wrap(
                            spacing: 8,
                            children: [
                              TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(routinesRepositoryProvider)
                                      .restoreRoutine(routine.id);
                                  if (!context.mounted) {
                                    return;
                                  }
                                  Navigator.of(context).pop();
                                },
                                child: const Text('Restore'),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(routinesRepositoryProvider)
                                      .deleteRoutine(routine.id);
                                  if (!context.mounted) {
                                    return;
                                  }
                                  Navigator.of(context).pop();
                                },
                                child: const Text(
                                  'Delete',
                                  style: TextStyle(color: Colors.redAccent),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reorderRoutines(
    WidgetRef ref,
    List<_RoutineListEntry> entries,
    int oldIndex,
    int newIndex,
  ) async {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        newIndex < 0 ||
        oldIndex >= entries.length ||
        newIndex >= entries.length) {
      return;
    }

    final orderedIds = entries.map((entry) => entry.routine.id).toList(growable: true);
    final movedId = orderedIds.removeAt(oldIndex);
    orderedIds.insert(newIndex, movedId);
    await ref.read(routinesRepositoryProvider).replaceManualOrder(orderedIds);
  }

  Widget _buildRoutineDragHandleVisual(BuildContext context, int routineId) {
    return Container(
      key: ValueKey('routine-drag-handle-$routineId'),
      width: 40,
      height: 40,
      alignment: Alignment.center,
      color: Colors.transparent,
      child: Container(
        width: 18,
        height: 4,
        decoration: BoxDecoration(
          color: AppTheme.mutedTextColor(context, opacity: 0.42),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class _RoutineCompletionBubble extends StatelessWidget {
  const _RoutineCompletionBubble({
    required this.routinesAsync,
    required this.logsAsync,
    required this.selectedDate,
  });

  final AsyncValue<List<RoutineItem>> routinesAsync;
  final AsyncValue<List<RoutineLog>> logsAsync;
  final DateTime selectedDate;

  @override
  Widget build(BuildContext context) {
    return routinesAsync.when(
      data: (routines) => logsAsync.when(
        data: (logs) {
          final dueToday = routines
              .where((routine) => isRoutineScheduledOnDate(routine, selectedDate))
              .toList(growable: false);
          final completedCount = logs.where((log) => log.completed).length;
          final totalCount = dueToday.length;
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
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.entry,
    required this.onToggle,
    required this.onEdit,
    required this.onLongPress,
    this.dragHandle,
  });

  final _RoutineListEntry entry;
  final ValueChanged<bool>? onToggle;
  final VoidCallback onEdit;
  final ValueChanged<Offset> onLongPress;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final isDisabled = !entry.isScheduledOnSelectedDate;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPressStart: (details) => onLongPress(details.globalPosition),
      child: GlassCard(
        onTap: onEdit,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            IgnorePointer(
              ignoring: isDisabled,
              child: Opacity(
                opacity: isDisabled ? 0.45 : 1,
                child: CustomCheckbox(
                  value: entry.completedOnSelectedDate,
                  onChanged: (value) {
                    if (onToggle == null) {
                      return;
                    }
                    onToggle!(value ?? false);
                  },
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                entry.routine.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDisabled
                      ? onSurface.withValues(alpha: 0.5)
                      : entry.completedOnSelectedDate
                          ? onSurface.withValues(alpha: 0.35)
                          : onSurface,
                  decoration: entry.completedOnSelectedDate
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
            ),
            if (dragHandle != null) ...[
              const SizedBox(width: 10),
              dragHandle!,
            ],
          ],
        ),
      ),
    );
  }
}

class _RoutineActionTile extends StatelessWidget {
  const _RoutineActionTile({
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
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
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
            color: isActive ? AppTheme.primary : onSurface.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton(
        icon: Icon(icon, size: 20, color: theme.colorScheme.onSurface),
        onPressed: onTap,
        padding: EdgeInsets.zero,
        splashRadius: 20,
      ),
    );
  }
}

class _RoutineListEntry {
  const _RoutineListEntry({
    required this.routine,
    required this.isScheduledOnSelectedDate,
    required this.completedOnSelectedDate,
  });

  factory _RoutineListEntry.fromData({
    required RoutineItem routine,
    required DateTime selectedDate,
    required bool completedOnSelectedDate,
  }) {
    final isScheduled = isRoutineScheduledOnDate(routine, selectedDate);
    return _RoutineListEntry(
      routine: routine,
      isScheduledOnSelectedDate: isScheduled,
      completedOnSelectedDate: completedOnSelectedDate,
    );
  }

  final RoutineItem routine;
  final bool isScheduledOnSelectedDate;
  final bool completedOnSelectedDate;
}

String _weekdayName(int weekday) {
  const days = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  if (weekday < 1 || weekday > 7) {
    return '';
  }
  return days[weekday - 1];
}

String _monthName(int month) {
  const months = <String>[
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
    'Dec',
  ];
  if (month < 1 || month > 12) {
    return '';
  }
  return months[month - 1];
}
