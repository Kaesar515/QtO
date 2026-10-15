import 'package:mind_flow/domain/calendar_date.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/label_codec.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';

enum _TaskEditorPlacementChoice { today, tomorrow, week, specificDay }

enum _TaskReminderChoice { none, atDueTime, oneHourBefore, custom }

class TaskEditorDialog extends ConsumerStatefulWidget {
  const TaskEditorDialog({
    super.key,
    this.task,
    this.sourceNoteId,
    this.initialTitle,
    this.initialDetails,
    this.initialCategory,
    this.initialDueAt,
    this.initialReminderAt,
    this.initialPriority,
    this.initialPlacement,
  });

  final Task? task;
  final int? sourceNoteId;
  final String? initialTitle;
  final String? initialDetails;
  final String? initialCategory;
  final DateTime? initialDueAt;
  final DateTime? initialReminderAt;
  final TaskPriority? initialPriority;
  final TaskPlacement? initialPlacement;

  @override
  ConsumerState<TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends ConsumerState<TaskEditorDialog> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _detailsController = TextEditingController();
  final FocusNode _titleFocusNode = FocusNode();

  late DateTime? _dueAt;
  late DateTime? _reminderAt;
  late TaskPriority _priority;
  late Set<String> _selectedLabels;
  late _TaskEditorPlacementChoice _placementChoice;
  late _TaskReminderChoice _reminderChoice;
  bool _isSaving = false;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.task?.title ?? widget.initialTitle ?? '';
    _detailsController.text =
        widget.task?.details ?? widget.initialDetails ?? '';
    _dueAt = widget.task?.dueAt ?? widget.initialDueAt;
    _reminderAt = widget.task?.reminderAt ?? widget.initialReminderAt;
    _priority =
        widget.initialPriority ?? TaskPriority.fromValue(widget.task?.priority);
    _selectedLabels =
        decodeStoredLabels(widget.task?.category ?? widget.initialCategory)
            .toSet();
    _placementChoice = _resolvePlacementChoice(
      widget.initialPlacement ??
          TaskPlacement.fromValue(widget.task?.placement, dueAt: _dueAt),
      _dueAt,
    );
    _reminderChoice = _resolveReminderChoice(
      dueAt: _dueAt,
      reminderAt: _reminderAt,
    );
    if (!_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        _titleFocusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _titleFocusNode.dispose();
    _titleController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appL10n(context);
    final theme = Theme.of(context);
    final dimColor = theme.colorScheme.onSurface.withValues(alpha: 0.32);
    final allLabels =
        ref.watch(allLabelRecordsProvider).asData?.value ?? const <AppLabel>[];

    return AppDialogShell(
      title: _isEditing
          ? localizedText(
              context,
              en: 'Edit Task',
              ar: 'تعديل المهمة',
              de: 'Aufgabe bearbeiten',
              ru: 'Изменить задачу',
            )
          : localizedText(
              context,
              en: 'New Task',
              ar: 'مهمة جديدة',
              de: 'Neue Aufgabe',
              ru: 'Новая задача',
            ),
      icon: Icons.check_circle_outline_rounded,
      maxWidth: 760,
      maxHeight: 760,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final useWideLayout =
              constraints.maxWidth >= 680 && textScale <= 1.15;
          final introFields = <Widget>[
            TextField(
              controller: _titleController,
              focusNode: _titleFocusNode,
              decoration: InputDecoration(
                hintText: localizedText(
                  context,
                  en: 'What needs to be done?',
                  ar: 'ما الذي يجب إنجازه؟',
                  de: 'Was muss erledigt werden?',
                  ru: 'Что нужно сделать?',
                ),
                hintStyle: TextStyle(color: dimColor),
                border: InputBorder.none,
              ),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _detailsController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: localizedText(
                  context,
                  en: 'Task note',
                  ar: 'ملاحظة المهمة',
                  de: 'Aufgabennotiz',
                  ru: 'Заметка к задаче',
                ),
                hintStyle: TextStyle(color: dimColor),
                border: InputBorder.none,
              ),
            ),
            const SizedBox(height: 14),
          ];
          final leftColumn = <Widget>[
            Text(
              localizedText(
                context,
                en: 'Labels',
                ar: 'الوسوم',
                de: 'Labels',
                ru: 'Метки',
              ),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _openLabelPicker,
                  icon: const Icon(Icons.label_outline_rounded, size: 16),
                  label: Text(
                    _selectedLabels.isEmpty
                        ? localizedText(
                            context,
                            en: 'Add labels',
                            ar: 'إضافة وسوم',
                            de: 'Labels hinzufügen',
                            ru: 'Добавить метки',
                          )
                        : localizedText(
                            context,
                            en: 'Edit labels',
                            ar: 'تعديل الوسوم',
                            de: 'Labels bearbeiten',
                            ru: 'Изменить метки',
                          ),
                  ),
                ),
                for (final label in _selectedLabels)
                  _TaskEditorLabelChip(
                    label: label,
                    selected: true,
                    onTap: () => _toggleLabel(label),
                    colorIndex: _colorIndexForLabel(allLabels, label),
                  ),
              ],
            ),
            if (allLabels.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final label
                      in allLabels.where((item) => !_containsLabel(item.name)))
                    _TaskEditorLabelChip(
                      label: label.name,
                      selected: false,
                      onTap: () => _toggleLabel(label.name),
                      colorIndex: label.defaultColorIndex,
                    ),
                ],
              ),
            ],
          ];
          final rightColumn = <Widget>[
            Text(
              localizedText(
                context,
                en: 'Priority',
                ar: 'الأولوية',
                de: 'Priorität',
                ru: 'Приоритет',
              ),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final priority in TaskPriority.values)
                  ChoiceChip(
                    label: Text(_priorityLabel(context, priority)),
                    selected: _priority == priority,
                    onSelected: (_) => setState(() => _priority = priority),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              localizedText(
                context,
                en: 'Placement',
                ar: 'الموضع',
                de: 'Einordnung',
                ru: 'Размещение',
              ),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final choice in _TaskEditorPlacementChoice.values)
                  ChoiceChip(
                    label: Text(_placementLabel(choice)),
                    selected: _placementChoice == choice,
                    onSelected: (_) => _selectPlacementChoice(choice, context),
                    showCheckmark: false,
                  ),
              ],
            ),
            if (_placementChoice != _TaskEditorPlacementChoice.week) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => _pickDueAt(context),
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: Text(
                  _dueAt == null
                      ? localizedText(
                          context,
                          en: 'Pick date & time',
                          ar: 'اختر التاريخ والوقت',
                          de: 'Datum und Uhrzeit wählen',
                          ru: 'Выбрать дату и время',
                        )
                      : _formatDateTimeLabel(context, _dueAt!),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              localizedText(
                context,
                en: 'Reminder',
                ar: 'تذكير',
                de: 'Erinnerung',
                ru: 'Напоминание',
              ),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final choice in _TaskReminderChoice.values)
                  ChoiceChip(
                    label: Text(_reminderLabel(choice)),
                    selected: _reminderChoice == choice,
                    onSelected: _reminderSelectionHandler(choice, context),
                    showCheckmark: false,
                  ),
              ],
            ),
            if (_reminderAt != null) ...[
              const SizedBox(height: 10),
              Text(
                localizedText(
                  context,
                  en: 'Reminder set for ${_formatDateTimeLabel(context, _reminderAt!)}',
                  ar: 'تم ضبط التذكير على ${_formatDateTimeLabel(context, _reminderAt!)}',
                  de: 'Erinnerung gesetzt für ${_formatDateTimeLabel(context, _reminderAt!)}',
                  ru: 'Напоминание установлено на ${_formatDateTimeLabel(context, _reminderAt!)}',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.mutedTextColor(context, opacity: 0.74),
                ),
              ),
            ],
          ];

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...introFields,
                if (useWideLayout) ...[
                  const Divider(),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: leftColumn,
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: rightColumn,
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  ...leftColumn,
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 14),
                  ...rightColumn,
                ],
                const SizedBox(height: 22),
                Row(
                  children: [
                    TextButton(
                      onPressed:
                          _isSaving ? null : () => Navigator.of(context).pop(),
                      child: Text(l10n.commonCancel),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _isSaving ? null : _saveTask,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.black,
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.commonSave),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _placementLabel(_TaskEditorPlacementChoice choice) {
    switch (choice) {
      case _TaskEditorPlacementChoice.today:
        return appL10n(context).taskScopeToday;
      case _TaskEditorPlacementChoice.tomorrow:
        return appL10n(context).taskScopeTomorrow;
      case _TaskEditorPlacementChoice.week:
        return localizedText(
          context,
          en: 'This week',
          ar: 'هذا الأسبوع',
          de: 'Diese Woche',
          ru: 'На этой неделе',
        );
      case _TaskEditorPlacementChoice.specificDay:
        return localizedText(
          context,
          en: 'Specific day',
          ar: 'يوم محدد',
          de: 'Bestimmter Tag',
          ru: 'Определенный день',
        );
    }
  }

  String _reminderLabel(_TaskReminderChoice choice) {
    switch (choice) {
      case _TaskReminderChoice.none:
        return localizedText(
          context,
          en: 'None',
          ar: 'بدون',
          de: 'Keine',
          ru: 'Нет',
        );
      case _TaskReminderChoice.atDueTime:
        return localizedText(
          context,
          en: 'At due time',
          ar: 'وقت الاستحقاق',
          de: 'Zum Fälligkeitszeitpunkt',
          ru: 'Во время срока',
        );
      case _TaskReminderChoice.oneHourBefore:
        return localizedText(
          context,
          en: '1 hour before',
          ar: 'قبل ساعة',
          de: '1 Stunde vorher',
          ru: 'За 1 час',
        );
      case _TaskReminderChoice.custom:
        return localizedText(
          context,
          en: 'Custom time',
          ar: 'وقت مخصص',
          de: 'Eigene Zeit',
          ru: 'Свое время',
        );
    }
  }

  String _priorityLabel(BuildContext context, TaskPriority priority) {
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

  _TaskEditorPlacementChoice _resolvePlacementChoice(
    TaskPlacement placement,
    DateTime? dueAt,
  ) {
    if (placement == TaskPlacement.week || placement == TaskPlacement.backlog) {
      return _TaskEditorPlacementChoice.week;
    }
    if (dueAt == null) {
      return placement == TaskPlacement.today
          ? _TaskEditorPlacementChoice.today
          : _TaskEditorPlacementChoice.week;
    }

    final normalized = DateTime(dueAt.year, dueAt.month, dueAt.day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.shiftCalendarDays(1);
    if (normalized == today) return _TaskEditorPlacementChoice.today;
    if (normalized == tomorrow) return _TaskEditorPlacementChoice.tomorrow;
    return _TaskEditorPlacementChoice.specificDay;
  }

  _TaskReminderChoice _resolveReminderChoice({
    required DateTime? dueAt,
    required DateTime? reminderAt,
  }) {
    if (reminderAt == null) {
      return _TaskReminderChoice.none;
    }
    if (dueAt != null) {
      if (_isSameMoment(reminderAt, dueAt)) {
        return _TaskReminderChoice.atDueTime;
      }
      if (_isSameMoment(
        reminderAt,
        dueAt.subtract(const Duration(hours: 1)),
      )) {
        return _TaskReminderChoice.oneHourBefore;
      }
    }
    return _TaskReminderChoice.custom;
  }

  bool _containsLabel(String label) {
    return _selectedLabels
        .any((item) => item.toLowerCase() == label.toLowerCase());
  }

  void _toggleLabel(String label) {
    setState(() {
      final existing = _selectedLabels
          .where((item) => item.toLowerCase() == label.toLowerCase())
          .toList(growable: false);
      if (existing.isNotEmpty) {
        _selectedLabels.removeAll(existing);
      } else {
        _selectedLabels.add(label);
      }
    });
  }

  Future<void> _openLabelPicker() async {
    final selection = await showDialog<Set<String>>(
      context: context,
      builder: (context) => LabelManagementDialog.pick(
        initialSelection: _selectedLabels,
      ),
    );
    if (selection == null || !mounted) return;
    setState(() {
      _selectedLabels = Set<String>.from(selection);
    });
  }

  int? _colorIndexForLabel(List<AppLabel> allLabels, String label) {
    for (final record in allLabels) {
      if (record.name.toLowerCase() == label.toLowerCase()) {
        return record.defaultColorIndex;
      }
    }
    return null;
  }

  Future<void> _selectPlacementChoice(
    _TaskEditorPlacementChoice choice,
    BuildContext dialogContext,
  ) async {
    switch (choice) {
      case _TaskEditorPlacementChoice.today:
        _setRelativeDay(0, _TaskEditorPlacementChoice.today);
        return;
      case _TaskEditorPlacementChoice.tomorrow:
        _setRelativeDay(1, _TaskEditorPlacementChoice.tomorrow);
        return;
      case _TaskEditorPlacementChoice.week:
        setState(() {
          _placementChoice = _TaskEditorPlacementChoice.week;
          _dueAt = null;
          if (_reminderChoice != _TaskReminderChoice.custom) {
            _reminderChoice = _TaskReminderChoice.none;
            _reminderAt = null;
          }
        });
        return;
      case _TaskEditorPlacementChoice.specificDay:
        await _pickDueAt(dialogContext);
        return;
    }
  }

  void _setRelativeDay(int offsetDays, _TaskEditorPlacementChoice choice) {
    final now = DateTime.now();
    final target =
        DateTime(now.year, now.month, now.day).shiftCalendarDays(offsetDays);
    final previous = _dueAt;
    setState(() {
      _placementChoice = choice;
      _dueAt = DateTime(
        target.year,
        target.month,
        target.day,
        previous?.hour ?? 0,
        previous?.minute ?? 0,
      );
      _syncReminderAfterDueChange();
    });
  }

  Future<void> _pickDueAt(BuildContext dialogContext) async {
    final initial = _dueAt ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: dialogContext,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted || !dialogContext.mounted) return;
    final pickedTime = await showTimePicker(
      context: dialogContext,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || !dialogContext.mounted) return;
    final today = DateTime.now();
    final todayDay = DateTime(today.year, today.month, today.day);
    final tomorrowDay = todayDay.shiftCalendarDays(1);
    final resolvedDay = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
    );
    setState(() {
      _dueAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? 0,
        pickedTime?.minute ?? 0,
      );
      _placementChoice = resolvedDay == todayDay
          ? _TaskEditorPlacementChoice.today
          : resolvedDay == tomorrowDay
              ? _TaskEditorPlacementChoice.tomorrow
              : _TaskEditorPlacementChoice.specificDay;
      _syncReminderAfterDueChange();
    });
  }

  ValueChanged<bool>? _reminderSelectionHandler(
    _TaskReminderChoice choice,
    BuildContext dialogContext,
  ) {
    final requiresDueAt = choice == _TaskReminderChoice.atDueTime ||
        choice == _TaskReminderChoice.oneHourBefore;
    if (requiresDueAt && _dueAt == null) {
      return null;
    }
    return (_) => _selectReminderChoice(choice, dialogContext);
  }

  Future<void> _selectReminderChoice(
    _TaskReminderChoice choice,
    BuildContext dialogContext,
  ) async {
    switch (choice) {
      case _TaskReminderChoice.none:
        setState(() {
          _reminderChoice = _TaskReminderChoice.none;
          _reminderAt = null;
        });
        return;
      case _TaskReminderChoice.atDueTime:
      case _TaskReminderChoice.oneHourBefore:
        setState(() {
          _reminderChoice = choice;
          _syncReminderAfterDueChange();
        });
        return;
      case _TaskReminderChoice.custom:
        final pickedReminder = await _pickReminderAt(dialogContext);
        if (pickedReminder == null || !mounted) {
          return;
        }
        setState(() {
          _reminderChoice = _TaskReminderChoice.custom;
          _reminderAt = pickedReminder;
        });
        return;
    }
  }

  Future<DateTime?> _pickReminderAt(BuildContext dialogContext) async {
    final initial = _reminderAt ?? _dueAt ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: dialogContext,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted || !dialogContext.mounted) {
      return null;
    }
    final pickedTime = await showTimePicker(
      context: dialogContext,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || !dialogContext.mounted) {
      return null;
    }
    return DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime?.hour ?? 0,
      pickedTime?.minute ?? 0,
    );
  }

  String _formatDateTimeLabel(BuildContext context, DateTime value) {
    final date = DateFormat('EEE, MMM d').format(value);
    final hasTime = value.hour != 0 || value.minute != 0;
    if (!hasTime) return date;
    return '$date - ${TimeOfDay.fromDateTime(value).format(context)}';
  }

  TaskPlacement _placementForSave() {
    switch (_placementChoice) {
      case _TaskEditorPlacementChoice.today:
        return TaskPlacement.today;
      case _TaskEditorPlacementChoice.tomorrow:
        return TaskPlacement.scheduled;
      case _TaskEditorPlacementChoice.week:
        return TaskPlacement.week;
      case _TaskEditorPlacementChoice.specificDay:
        if (_dueAt == null) return TaskPlacement.week;
        final normalized = DateTime(_dueAt!.year, _dueAt!.month, _dueAt!.day);
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        return normalized == today
            ? TaskPlacement.today
            : TaskPlacement.scheduled;
    }
  }

  Future<void> _saveTask() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      return;
    }

    final navigator = Navigator.of(context);
    setState(() => _isSaving = true);
    try {
      final repo = ref.read(tasksRepositoryProvider);
      final details = _detailsController.text.trim();
      final encodedLabels = encodeStoredLabels(_selectedLabels);
      final placement = _placementForSave();
      final dueAt = placement == TaskPlacement.week ? null : _dueAt;
      final reminderAt = _resolvedReminderAtForSave();

      if (_isEditing) {
        await repo.updateTask(
          widget.task!.copyWith(
            title: title,
            details: Value(details.isEmpty ? null : details),
            category: Value(encodedLabels),
            dueAt: Value(dueAt),
            reminderAt: Value(reminderAt),
            placement: placement.value,
            priority: _priority.value,
          ),
        );
      } else {
        await repo.addTask(
          sourceNoteId: widget.sourceNoteId,
          title: title,
          details: details.isEmpty ? null : details,
          category: encodedLabels,
          dueAt: dueAt,
          reminderAt: reminderAt,
          placement: placement,
          priority: _priority,
        );
      }

      if (!mounted) return;
      navigator.pop();
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  DateTime? _resolvedReminderAtForSave() {
    if (_reminderChoice == _TaskReminderChoice.none) {
      return null;
    }
    if (_reminderChoice == _TaskReminderChoice.custom) {
      return _reminderAt;
    }
    return _dueAt == null ? null : _derivedReminderFromDueAt(_dueAt!);
  }

  void _syncReminderAfterDueChange() {
    if (_reminderChoice == _TaskReminderChoice.none) {
      _reminderAt = null;
      return;
    }
    if (_reminderChoice == _TaskReminderChoice.custom) {
      return;
    }
    if (_dueAt == null) {
      _reminderChoice = _TaskReminderChoice.none;
      _reminderAt = null;
      return;
    }
    _reminderAt = _derivedReminderFromDueAt(_dueAt!);
  }

  DateTime _derivedReminderFromDueAt(DateTime dueAt) {
    switch (_reminderChoice) {
      case _TaskReminderChoice.atDueTime:
        return dueAt;
      case _TaskReminderChoice.oneHourBefore:
        return dueAt.subtract(const Duration(hours: 1));
      case _TaskReminderChoice.none:
      case _TaskReminderChoice.custom:
        return dueAt;
    }
  }

  bool _isSameMoment(DateTime first, DateTime second) {
    return first.millisecondsSinceEpoch == second.millisecondsSinceEpoch;
  }
}

class _TaskEditorLabelChip extends StatelessWidget {
  const _TaskEditorLabelChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorIndex,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? colorIndex;

  @override
  Widget build(BuildContext context) {
    final accent = (colorIndex != null &&
            colorIndex! > 0 &&
            colorIndex! < AppTheme.noteAccents.length)
        ? AppTheme.noteAccents[colorIndex!]
        : AppTheme.primary;

    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      side: BorderSide(color: accent.withValues(alpha: 0.32)),
      backgroundColor: Theme.of(context).colorScheme.surface,
      selectedColor: accent.withValues(alpha: 0.14),
      labelStyle: TextStyle(
        color: selected
            ? accent
            : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.74),
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
