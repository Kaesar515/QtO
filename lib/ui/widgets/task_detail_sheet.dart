import 'package:mind_flow/domain/calendar_date.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_top_notification.dart';
import 'package:mind_flow/ui/widgets/note_editor_dialog.dart';
import 'package:mind_flow/ui/widgets/task_editor_dialog.dart';

class TaskDetailSheet extends ConsumerStatefulWidget {
  const TaskDetailSheet({
    super.key,
    required this.task,
  });

  final Task task;

  @override
  ConsumerState<TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends ConsumerState<TaskDetailSheet> {
  bool _showOriginalSource = false;

  @override
  Widget build(BuildContext context) {
    final notesRepo = ref.read(notesRepositoryProvider);
    final priority = TaskPriority.fromValue(widget.task.priority);
    final labels = decodeStoredLabels(widget.task.category);
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 46,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.task.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Pill(text: priority.label, color: _priorityColor(priority)),
                  _Pill(
                    text: _placementLabel(
                      TaskPlacement.fromValue(
                        widget.task.placement,
                        dueAt: widget.task.dueAt,
                      ),
                    ),
                    color: AppTheme.primary,
                  ),
                  for (final label in labels)
                    _Pill(
                      text: label,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                ],
              ),
              if (widget.task.details?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 16),
                Text(
                  widget.task.details!.trim(),
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                ),
              ],
              if (widget.task.dueAt != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 16),
                    const SizedBox(width: 8),
                    Text(_formatDueLabel(widget.task.dueAt!)),
                  ],
                ),
              ],
              if (widget.task.reminderAt != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.notifications_active_outlined, size: 16),
                    const SizedBox(width: 8),
                    Text('Reminder ${_formatDueLabel(widget.task.reminderAt!)}'),
                  ],
                ),
              ],
              const SizedBox(height: 22),
              Text(
                'Reschedule',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ActionChip(
                    label: 'Yesterday',
                    onTap: () => _moveToRelativeDay(-1),
                  ),
                  _ActionChip(
                    label: 'Today',
                    onTap: _moveToToday,
                  ),
                  _ActionChip(
                    label: 'Tomorrow',
                    onTap: () => _moveToRelativeDay(1),
                  ),
                  _ActionChip(
                    label: 'This week',
                    onTap: _moveToWeek,
                  ),
                  _ActionChip(
                    label: 'Pick date',
                    onTap: () => _pickDateTime(context),
                  ),
                ],
              ),
              if (widget.task.sourceNoteId != null) ...[
                const SizedBox(height: 24),
                FutureBuilder<Note?>(
                  future: notesRepo.getNoteById(widget.task.sourceNoteId!),
                  builder: (context, snapshot) {
                    final note = snapshot.data;
                    if (note == null) {
                      return const SizedBox.shrink();
                    }
                    final refined = note.refinedText?.trim();
                    final hasToggle =
                        refined != null && refined.isNotEmpty && refined != note.originalText.trim();
                    final preview =
                        _showOriginalSource || !hasToggle
                            ? note.originalText
                            : refined;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Source note',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            if (hasToggle)
                              TextButton(
                                onPressed: () => setState(
                                  () => _showOriginalSource = !_showOriginalSource,
                                ),
                                child: Text(
                                  _showOriginalSource
                                      ? 'Show refined'
                                      : 'Show original',
                                ),
                              ),
                            TextButton(
                              onPressed: () async {
                                final noteContext = context;
                                final attachments =
                                    await notesRepo.getAttachmentsForNote(note.id);
                                if (!mounted || !noteContext.mounted) return;
                                await showDialog<void>(
                                  context: noteContext,
                                  barrierDismissible: false,
                                  builder: (context) => NoteEditorDialog(
                                    note: note,
                                    initialAttachments: attachments,
                                  ),
                                );
                              },
                              child: const Text('Open source note'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppTheme.borderColorFor(
                                context,
                                opacity: 0.78,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                note.title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                preview.trim().isEmpty
                                    ? 'No note text available.'
                                    : preview,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ActionChip(
                    label: 'Edit task',
                    onTap: () async {
                      final sheetContext = context;
                      final navigator = Navigator.of(sheetContext);
                      await showDialog<void>(
                        context: sheetContext,
                        builder: (context) => TaskEditorDialog(task: widget.task),
                      );
                      if (!mounted) return;
                      navigator.pop();
                    },
                  ),
                  if (widget.task.archivedAt == null)
                    _ActionChip(
                      label: 'Archive',
                      onTap: () async {
                        final navigator = Navigator.of(context);
                        await ref
                            .read(tasksRepositoryProvider)
                            .archiveTask(widget.task.id);
                        if (!mounted) return;
                        navigator.pop();
                      },
                    )
                  else
                    _ActionChip(
                      label: 'Restore',
                      onTap: () async {
                        final navigator = Navigator.of(context);
                        await ref
                            .read(tasksRepositoryProvider)
                            .restoreTask(widget.task.id);
                        if (!mounted) return;
                        navigator.pop();
                      },
                    ),
                  _ActionChip(
                    label: 'Delete',
                    destructive: true,
                    onTap: () async {
                      final navigator = Navigator.of(context);
                      await ref
                          .read(tasksRepositoryProvider)
                          .deleteTask(widget.task.id);
                      if (!mounted) return;
                      AppTopNotification.show(
                        context,
                        message: 'Task moved to Trash.',
                        tone: AppTopNotificationTone.info,
                        actionLabel: 'Undo',
                        onActionPressed: () {
                          ref
                              .read(tasksRepositoryProvider)
                              .restoreTaskFromTrash(widget.task.id);
                        },
                      );
                      navigator.pop();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _priorityColor(TaskPriority priority) {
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

  String _placementLabel(TaskPlacement placement) {
    switch (placement) {
      case TaskPlacement.today:
        return 'Today';
      case TaskPlacement.week:
        return 'This Week';
      case TaskPlacement.scheduled:
        return 'Scheduled';
      case TaskPlacement.backlog:
        return 'Backlog';
    }
  }

  String _formatDueLabel(DateTime dueAt) {
    final hasTime = dueAt.hour != 0 || dueAt.minute != 0;
    return hasTime
        ? DateFormat('yyyy-MM-dd HH:mm').format(dueAt)
        : DateFormat('yyyy-MM-dd').format(dueAt);
  }

  Future<void> _moveToRelativeDay(int offsetDays) async {
    final navigator = Navigator.of(context);
    final now = DateTime.now();
    final next = DateTime(
      now.year,
      now.month,
      now.day,
    ).shiftCalendarDays(offsetDays);
    await ref.read(tasksRepositoryProvider).rescheduleTask(
          widget.task.id,
          dueAt: next,
          placement:
              offsetDays == 0 ? TaskPlacement.today : TaskPlacement.scheduled,
        );
    if (!mounted) return;
    navigator.pop();
  }

  Future<void> _moveToToday() => _moveToRelativeDay(0);

  Future<void> _moveToWeek() async {
    final navigator = Navigator.of(context);
    await ref.read(tasksRepositoryProvider).rescheduleTask(
          widget.task.id,
          dueAt: null,
          placement: TaskPlacement.week,
        );
    if (!mounted) return;
    navigator.pop();
  }

  Future<void> _pickDateTime(BuildContext dialogContext) async {
    final initial = widget.task.dueAt ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: dialogContext,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted || !dialogContext.mounted) return;
    final navigator = Navigator.of(dialogContext);
    final pickedTime = await showTimePicker(
      context: dialogContext,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || !dialogContext.mounted) return;
    final dueAt = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime?.hour ?? 0,
      pickedTime?.minute ?? 0,
    );
    await ref.read(tasksRepositoryProvider).rescheduleTask(
          widget.task.id,
          dueAt: dueAt,
          placement: TaskPlacement.scheduled,
        );
    if (!mounted) return;
    navigator.pop();
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.color,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label),
      onPressed: onTap,
      side: BorderSide(
        color: destructive
            ? Colors.redAccent.withValues(alpha: 0.4)
            : AppTheme.borderColorFor(context, opacity: 0.84),
      ),
      labelStyle: TextStyle(
        color: destructive ? Colors.redAccent : null,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: Theme.of(context).colorScheme.surface,
    );
  }
}
