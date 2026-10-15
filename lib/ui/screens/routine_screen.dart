import 'package:mind_flow/domain/calendar_date.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/domain/routine_schedule.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/components/app_menu_option_row.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/components/custom_checkbox.dart';
import 'package:mind_flow/ui/components/glass_card.dart';
import 'package:mind_flow/ui/components/header_title_count.dart';
import 'package:mind_flow/ui/layout/app_breakpoints.dart';
import 'package:mind_flow/ui/state/app_shell_controller.dart';
import 'package:mind_flow/ui/widgets/routine_editor_dialog.dart';

final selectedRoutineDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

enum _RoutineSortMode { manual, time }

final selectedRoutineSortProvider =
    StateProvider<_RoutineSortMode>((ref) => _RoutineSortMode.manual);

final activeRoutinesProvider =
    StreamProvider.autoDispose<List<RoutineItem>>((ref) {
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

class RoutineScreen extends ConsumerStatefulWidget {
  const RoutineScreen({super.key, this.initialRoutineId, this.reminderRequest});
  final int? initialRoutineId;
  final String? reminderRequest;
  @override
  ConsumerState<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends ConsumerState<RoutineScreen> {
  int _reminderTargetGeneration = 0;
  @override
  void initState() { super.initState(); _openReminderTarget(); }
  @override
  void didUpdateWidget(covariant RoutineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRoutineId != widget.initialRoutineId ||
        oldWidget.reminderRequest != widget.reminderRequest) { _openReminderTarget(); }
  }
  void _openReminderTarget() {
    final generation = ++_reminderTargetGeneration;
    final id = widget.initialRoutineId;
    if (id == null) { return; }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final routine = await ref.read(routinesRepositoryProvider).getRoutineById(id);
      if (!mounted || generation != _reminderTargetGeneration) { return; }
      if (routine == null || routine.trashedAt != null || routine.archived) {
        AppTopNotification.show(context, message: localizedText(context,
          en: 'This routine is no longer available.', de: 'Diese Routine ist nicht mehr verfügbar.',
          ar: 'لم يعد هذا الروتين متاحًا.', ru: 'Эта рутина больше недоступна.'),
          tone: AppTopNotificationTone.warning);
        return;
      }
      ref.read(selectedRoutineDateProvider.notifier).state = normalizeRoutineDate(DateTime.now());
      _showRoutineEditor(context, routine: routine);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final horizontalInset =
        responsiveHorizontalInset(MediaQuery.sizeOf(context).width);
    final routinesAsync = ref.watch(activeRoutinesProvider);
    final archivedAsync = ref.watch(archivedRoutinesProvider);
    final logsAsync = ref.watch(selectedRoutineLogsProvider);
    final sortMode = ref.watch(selectedRoutineSortProvider);
    final selectedDate =
        normalizeRoutineDate(ref.watch(selectedRoutineDateProvider));
    final today = normalizeRoutineDate(DateTime.now());

    final selectedDateLabel = DateFormat(
      'EEEE, MMM d',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(selectedDate);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final padding = responsiveScreenPadding(constraints.maxWidth);
                  final isPhone = isPhoneLayout(constraints.maxWidth);
                  final actionSpacing = isPhone ? 8.0 : 12.0;

                  final titleBlock = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HeaderTitleCount(
                        title: l10n.routineTitle,
                        countText: _routineCompletionText(
                          routinesAsync,
                          logsAsync,
                          selectedDate,
                        ),
                        titleFontSize: isPhone ? 28 : 32,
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
                  );

                  final actionBlock = FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        PopupMenuButton<_RoutineSortMode>(
                          tooltip: l10n.routineSortTooltip,
                          onSelected: (mode) => ref
                              .read(selectedRoutineSortProvider.notifier)
                              .state = mode,
                          color: AppTheme.menuSurfaceColor(context),
                          offset: const Offset(0, 54),
                          shape: AppTheme.popupMenuShape(context),
                          itemBuilder: (context) => [
                            for (final mode in _RoutineSortMode.values)
                              PopupMenuItem<_RoutineSortMode>(
                                value: mode,
                                padding: EdgeInsets.zero,
                                child: AppMenuOptionRow(
                                  icon: mode == _RoutineSortMode.time
                                      ? Icons.schedule_rounded
                                      : Icons.drag_indicator_rounded,
                                  label: mode == _RoutineSortMode.time
                                      ? l10n.routineSortTime
                                      : l10n.routineSortCustom,
                                  active: mode == sortMode,
                                ),
                              ),
                          ],
                          child: const AppIconActionButton(
                            icon: Icons.sort_rounded,
                            onTap: null,
                            surface: false,
                            size: 44,
                            iconSize: 24,
                            borderRadius: 14,
                          ),
                        ),
                        SizedBox(width: actionSpacing),
                        AppIconActionButton(
                          icon: Icons.archive_outlined,
                          onTap: () => _showArchivedRoutinesSheet(
                            context,
                            ref,
                            archivedAsync.asData?.value ??
                                const <RoutineItem>[],
                          ),
                          surface: false,
                          size: 44,
                          iconSize: 24,
                          borderRadius: 14,
                        ),
                        SizedBox(width: actionSpacing),
                        const AppIconActionButton(
                          icon: Icons.menu_rounded,
                          onTap: openAppShellSettingsPanel,
                          surface: false,
                          size: 44,
                          iconSize: 24,
                          borderRadius: 14,
                        ),
                      ],
                    ),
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
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontalInset, 0, horizontalInset, 8),
                child: Row(
                  children: [
                    AppIconActionButton(
                      icon: Icons.chevron_left,
                      onTap: () {
                        ref.read(selectedRoutineDateProvider.notifier).state =
                            selectedDate.shiftCalendarDays(-(1));
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DateNavigator(
                        label:
                            selectedDate == today
                                ? l10n.routineTodayLabel
                                : selectedDateLabel,
                        isActive: selectedDate == today,
                        onTap: () {
                          ref.read(selectedRoutineDateProvider.notifier).state =
                              today;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppIconActionButton(
                      icon: Icons.chevron_right,
                      onTap: () {
                        ref.read(selectedRoutineDateProvider.notifier).state =
                            selectedDate.shiftCalendarDays(1);
                      },
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalInset,
                  12,
                  horizontalInset,
                  12,
                ),
                child: _SectionLabel(label: l10n.routineChecklistSection),
              ),
            ),
            routinesAsync.when(
              skipLoadingOnReload: true,
              skipLoadingOnRefresh: true,
              data: (routines) => logsAsync.when(
                skipLoadingOnReload: true,
                skipLoadingOnRefresh: true,
                data: (selectedLogs) {
                  if (routines.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(48),
                        child: Center(
                          child: Text(
                            l10n.routineEmptyTitle,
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
                  final orderedEntries = _sortRoutineEntries(
                    entries,
                    sortMode: sortMode,
                  );
                  final dragEnabled = sortMode == _RoutineSortMode.manual;

                  return SliverPadding(
                    padding:
                        EdgeInsets.symmetric(horizontal: horizontalInset),
                    sliver: dragEnabled
                        ? SliverReorderableList(
                            itemCount: orderedEntries.length,
                            onReorder: (oldIndex, newIndex) => _reorderRoutines(
                              ref,
                              orderedEntries,
                              oldIndex,
                              newIndex,
                            ),
                            proxyDecorator: (child, _, __) => Material(
                              color: Colors.transparent,
                              child: child,
                            ),
                            itemBuilder: (context, index) {
                              return _buildRoutineRow(
                                context,
                                ref,
                                entry: orderedEntries[index],
                                selectedDate: selectedDate,
                                index: index,
                                dragEnabled: true,
                              );
                            },
                          )
                        : SliverList.builder(
                            itemCount: orderedEntries.length,
                            itemBuilder: (context, index) {
                              return _buildRoutineRow(
                                context,
                                ref,
                                entry: orderedEntries[index],
                                selectedDate: selectedDate,
                                index: index,
                                dragEnabled: false,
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
                  child: Center(
                    child: Text(
                      localizedText(
                        context,
                        en: 'Error loading routine logs: $e',
                        ar: 'خطأ في تحميل سجلات الروتين: $e',
                        de: 'Fehler beim Laden der Routinenprotokolle: $e',
                        ru: 'Ошибка загрузки журналов рутины: $e',
                      ),
                    ),
                  ),
                ),
              ),
              loading: () => const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              error: (e, __) => SliverFillRemaining(
                child: Center(
                  child: Text(
                    localizedText(
                      context,
                      en: 'Error loading routines: $e',
                      ar: 'خطأ في تحميل الروتينات: $e',
                      de: 'Fehler beim Laden der Routinen: $e',
                      ru: 'Ошибка загрузки рутин: $e',
                    ),
                  ),
                ),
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
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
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
      barrierLabel: localizedText(
        context,
        en: 'Routine actions',
        ar: 'إجراءات الروتين',
        de: 'Routine-Aktionen',
        ru: 'Действия рутины',
      ),
      barrierDismissible: true,
      barrierColor: Colors.transparent,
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
                    boxShadow: AppTheme.panelShadow(context),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RoutineActionTile(
                        icon: Icons.edit_outlined,
                        label: localizedText(
                          context,
                          en: 'Edit routine',
                          ar: 'تعديل الروتين',
                          de: 'Routine bearbeiten',
                          ru: 'Изменить рутину',
                        ),
                        onTap: () => runAction(() async {
                          _showRoutineEditor(context, routine: routine);
                        }),
                      ),
                      _RoutineActionTile(
                        icon: Icons.archive_outlined,
                        label: localizedText(
                          context,
                          en: 'Archive routine',
                          ar: 'أرشفة الروتين',
                          de: 'Routine archivieren',
                          ru: 'Архивировать рутину',
                        ),
                        onTap: () => runAction(() async {
                          await ref
                              .read(routinesRepositoryProvider)
                              .archiveRoutine(routine.id);
                        }),
                      ),
                      _RoutineActionTile(
                        icon: Icons.delete_outline_rounded,
                        label: localizedText(
                          context,
                          en: 'Delete routine',
                          ar: 'حذف الروتين',
                          de: 'Routine löschen',
                          ru: 'Удалить рутину',
                        ),
                        destructive: true,
                        onTap: () => runAction(() async {
                          await ref
                              .read(routinesRepositoryProvider)
                              .deleteRoutine(routine.id);
                          if (!context.mounted) {
                            return;
                          }
                          _showRoutineTrashUndo(context, ref, routine.id);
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
          child: child,
        );
      },
    );
  }

  Future<void> _showArchivedRoutinesSheet(
    BuildContext context,
    WidgetRef ref,
    List<RoutineItem> archived,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialogShell(
        title: localizedText(
          context,
          en: 'Archived Routines',
          ar: 'الروتينات المؤرشفة',
          de: 'Archivierte Routinen',
          ru: 'Архивированные рутины',
        ),
        icon: Icons.archive_outlined,
        maxWidth: 560,
        maxHeight: 560,
        bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: archived.isEmpty
            ? Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    localizedText(
                      context,
                      en: 'No archived routines yet.',
                      ar: 'لا توجد روتينات مؤرشفة بعد.',
                      de: 'Noch keine archivierten Routinen.',
                      ru: 'Пока нет архивированных рутин.',
                    ),
                  ),
                ),
              )
            : ListView.separated(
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
                      subtitle: Text(
                        _formatRoutineMetaLabel(context, routine) ??
                            formatRoutineScheduleSummary(
                              routine,
                              languageCode:
                                  Localizations.localeOf(context).languageCode,
                            ),
                      ),
                      trailing: Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(routinesRepositoryProvider)
                                  .restoreRoutine(routine.id);
                              if (!dialogContext.mounted) {
                                return;
                              }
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
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(routinesRepositoryProvider)
                                  .deleteRoutine(routine.id);
                              if (!dialogContext.mounted) {
                                return;
                              }
                              Navigator.of(dialogContext).pop();
                              if (!context.mounted) {
                                return;
                              }
                              _showRoutineTrashUndo(context, ref, routine.id);
                            },
                            child: Text(
                              localizedText(
                                context,
                                en: 'Delete',
                                ar: 'حذف',
                                de: 'Löschen',
                                ru: 'Удалить',
                              ),
                              style: const TextStyle(color: Colors.redAccent),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  void _showRoutineTrashUndo(
    BuildContext context,
    WidgetRef ref,
    int routineId,
  ) {
    AppTopNotification.show(
      context,
      message: localizedText(
        context,
        en: 'Routine moved to Trash.',
        ar: 'تم نقل الروتين إلى سلة المهملات.',
        de: 'Routine in den Papierkorb verschoben.',
        ru: 'Рутина перемещена в корзину.',
      ),
      tone: AppTopNotificationTone.info,
      actionLabel: localizedText(
        context,
        en: 'Undo',
        ar: 'تراجع',
        de: 'Rückgängig',
        ru: 'Отменить',
      ),
      onActionPressed: () {
        ref.read(routinesRepositoryProvider).restoreRoutineFromTrash(routineId);
      },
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

    final orderedIds =
        entries.map((entry) => entry.routine.id).toList(growable: true);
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

  Widget _buildRoutineRow(
    BuildContext context,
    WidgetRef ref, {
    required _RoutineListEntry entry,
    required DateTime selectedDate,
    required int index,
    required bool dragEnabled,
  }) {
    return RepaintBoundary(
      key: ValueKey('routine-reorder-item-${entry.routine.id}'),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _RoutineCard(
          entry: entry,
          onToggle: entry.isScheduledOnSelectedDate
              ? (value) => ref.read(routinesRepositoryProvider).toggleRoutineCompletion(
                    entry.routine.id,
                    selectedDate,
                    value,
                  )
              : null,
          onEdit: () => _showRoutineEditor(context, routine: entry.routine),
          onLongPress: (position) => _showRoutineActionsSheet(
            context,
            ref,
            routine: entry.routine,
            globalPosition: position,
          ),
          dragHandle: dragEnabled
              ? ReorderableDelayedDragStartListener(
                  index: index,
                  child: _buildRoutineDragHandleVisual(
                    context,
                    entry.routine.id,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  List<_RoutineListEntry> _sortRoutineEntries(
    List<_RoutineListEntry> entries, {
    required _RoutineSortMode sortMode,
  }) {
    final sorted = List<_RoutineListEntry>.from(entries);
    sorted.sort((a, b) {
      final completionCompare = (a.completedOnSelectedDate ? 1 : 0).compareTo(
        b.completedOnSelectedDate ? 1 : 0,
      );
      if (completionCompare != 0) {
        return completionCompare;
      }

      if (sortMode == _RoutineSortMode.manual) {
        final manualCompare =
            a.routine.manualOrder.compareTo(b.routine.manualOrder);
        if (manualCompare != 0) {
          return manualCompare;
        }
        final createdCompare =
            a.routine.createdAt.compareTo(b.routine.createdAt);
        if (createdCompare != 0) {
          return createdCompare;
        }
        return a.routine.id.compareTo(b.routine.id);
      }

      final aMinutes = a.routine.scheduledMinutes;
      final bMinutes = b.routine.scheduledMinutes;
      if (aMinutes != null && bMinutes != null) {
        final compare = aMinutes.compareTo(bMinutes);
        if (compare != 0) {
          return compare;
        }
      } else if (aMinutes != null || bMinutes != null) {
        return aMinutes == null ? 1 : -1;
      }

      final manualCompare =
          a.routine.manualOrder.compareTo(b.routine.manualOrder);
      if (manualCompare != 0) {
        return manualCompare;
      }
      final createdCompare =
          a.routine.createdAt.compareTo(b.routine.createdAt);
      if (createdCompare != 0) {
        return createdCompare;
      }
      return a.routine.id.compareTo(b.routine.id);
    });
    return sorted;
  }
}

String _routineCompletionText(
  AsyncValue<List<RoutineItem>> routinesAsync,
  AsyncValue<List<RoutineLog>> logsAsync,
  DateTime selectedDate,
) {
  final routines = routinesAsync.valueOrNull ?? const <RoutineItem>[];
  final logs = logsAsync.valueOrNull ?? const <RoutineLog>[];
  final dueCount = routines
      .where((routine) => isRoutineScheduledOnDate(routine, selectedDate))
      .length;
  final completedCount = logs.where((log) => log.completed).length;
  return '$completedCount/$dueCount';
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
    final metaLabel = _formatRoutineMetaLabel(context, entry.routine);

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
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
                  if (metaLabel != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      metaLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDisabled
                            ? onSurface.withValues(alpha: 0.34)
                            : AppTheme.mutedTextColor(context, opacity: 0.82),
                      ),
                    ),
                  ],
                ],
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
            color:
                isActive ? AppTheme.primary : onSurface.withValues(alpha: 0.7),
          ),
        ),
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

String? _formatRoutineMetaLabel(BuildContext context, RoutineItem routine) {
  final parts = <String>[];
  if (routine.scheduledMinutes != null) {
    parts.add(_formatRoutineMinutes(context, routine.scheduledMinutes!));
  }
  final scheduleLabel = formatRoutineScheduleSummary(
    routine,
    languageCode: Localizations.localeOf(context).languageCode,
  );
  if (normalizeRoutineRepeatPattern(routine.repeatPattern) != 'daily' ||
      parts.isNotEmpty) {
    parts.add(scheduleLabel);
  }
  if (parts.isEmpty) {
    return null;
  }
  return parts.join(' · ');
}

String _formatRoutineMinutes(BuildContext context, int minutes) {
  final value = DateTime(2026, 1, 1, minutes ~/ 60, minutes % 60);
  return TimeOfDay.fromDateTime(value).format(context);
}
