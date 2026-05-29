import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/domain/routine_schedule.dart';
import 'package:mind_flow/l10n/app_l10n.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_dialog_shell.dart';

class RoutineEditorDialog extends ConsumerStatefulWidget {
  const RoutineEditorDialog({
    super.key,
    this.routine,
  });

  final RoutineItem? routine;

  @override
  ConsumerState<RoutineEditorDialog> createState() =>
      _RoutineEditorDialogState();
}

class _RoutineEditorDialogState extends ConsumerState<RoutineEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _detailsController;
  final FocusNode _titleFocusNode = FocusNode();
  late String _repeatPattern;
  late Set<int> _selectedDays;
  late int? _scheduledMinutes;
  late int? _reminderMinutes;

  bool get _isEditing => widget.routine != null;

  @override
  void initState() {
    super.initState();
    final routine = widget.routine;
    _titleController = TextEditingController(text: routine?.title ?? '');
    _detailsController = TextEditingController(text: routine?.details ?? '');
    _repeatPattern =
        normalizeRoutineRepeatPattern(routine?.repeatPattern ?? 'daily');
    _selectedDays = routine == null
        ? <int>{DateTime.now().weekday}
        : routineScheduledWeekdays(routine);
    _scheduledMinutes = routine?.scheduledMinutes;
    _reminderMinutes = routine?.reminderMinutes;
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
    final locale = Localizations.localeOf(context).languageCode;
    final l10n = appL10n(context);
    final theme = Theme.of(context);
    final dimColor = theme.colorScheme.onSurface.withValues(alpha: 0.3);

    return AppDialogShell(
      title: _isEditing
          ? localizedText(
              context,
              en: 'Edit Routine',
              ar: 'تعديل الروتين',
              de: 'Routine bearbeiten',
              ru: 'Изменить рутину',
            )
          : localizedText(
              context,
              en: 'New Routine',
              ar: 'روتين جديد',
              de: 'Neue Routine',
              ru: 'Новая рутина',
            ),
      icon: Icons.repeat_rounded,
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
                  en: 'What routine do you want to track?',
                  ar: 'ما الروتين الذي تريد متابعته؟',
                  de: 'Welche Routine willst du verfolgen?',
                  ru: 'Какую рутину вы хотите отслеживать?',
                ),
                hintStyle: TextStyle(color: dimColor),
                border: InputBorder.none,
              ),
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _detailsController,
              decoration: InputDecoration(
                hintText: localizedText(
                  context,
                  en: 'Details (optional)',
                  ar: 'التفاصيل (اختياري)',
                  de: 'Details (optional)',
                  ru: 'Детали (необязательно)',
                ),
                hintStyle: TextStyle(color: dimColor),
                border: InputBorder.none,
                icon: Icon(
                  Icons.short_text_rounded,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ];
          final leftColumn = <Widget>[
            Text(
              localizedText(
                context,
                en: 'Schedule',
                ar: 'الجدول',
                de: 'Zeitplan',
                ru: 'Расписание',
              ),
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.mutedTextColor(context, opacity: 0.78),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PatternChip(
                  label: localizedText(
                    context,
                    en: 'Daily',
                    ar: 'يوميًا',
                    de: 'Täglich',
                    ru: 'Ежедневно',
                  ),
                  active: _repeatPattern == 'daily',
                  onTap: () => setState(() => _repeatPattern = 'daily'),
                ),
                _PatternChip(
                  label: localizedText(
                    context,
                    en: 'Weekly',
                    ar: 'أسبوعيًا',
                    de: 'Wöchentlich',
                    ru: 'Еженедельно',
                  ),
                  active: _repeatPattern == 'weekly',
                  onTap: () => setState(() {
                    _repeatPattern = 'weekly';
                    final orderedDays = _selectedDays.toList()..sort();
                    _selectedDays = <int>{
                      orderedDays.isEmpty
                          ? DateTime.now().weekday
                          : orderedDays.first,
                    };
                  }),
                ),
                _PatternChip(
                  label: localizedText(
                    context,
                    en: 'Weekdays',
                    ar: 'أيام الأسبوع',
                    de: 'Werktage',
                    ru: 'Будни',
                  ),
                  active: _repeatPattern == 'weekdays',
                  onTap: () => setState(() => _repeatPattern = 'weekdays'),
                ),
                _PatternChip(
                  label: localizedText(
                    context,
                    en: 'Selected days',
                    ar: 'أيام محددة',
                    de: 'Ausgewählte Tage',
                    ru: 'Выбранные дни',
                  ),
                  active: _repeatPattern == 'selected_days',
                  onTap: () => setState(() {
                    _repeatPattern = 'selected_days';
                    _selectedDays = _selectedDays.isEmpty
                        ? <int>{DateTime.now().weekday}
                        : _selectedDays;
                  }),
                ),
              ],
            ),
            if (_repeatPattern == 'weekly' ||
                _repeatPattern == 'selected_days') ...[
              const SizedBox(height: 18),
              Text(
                _repeatPattern == 'weekly'
                    ? localizedText(
                        context,
                        en: 'Repeat on',
                        ar: 'يتكرر في',
                        de: 'Wiederholen am',
                        ru: 'Повторять по',
                      )
                    : localizedText(
                        context,
                        en: 'Repeat days',
                        ar: 'أيام التكرار',
                        de: 'Wiederholungstage',
                        ru: 'Дни повтора',
                      ),
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.mutedTextColor(context, opacity: 0.74),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var weekday = 1; weekday <= 7; weekday++)
                    _PatternChip(
                      label: weekdayShortLabel(
                        weekday,
                        languageCode: locale,
                      ),
                      active: _selectedDays.contains(weekday),
                      onTap: () => setState(() {
                        if (_repeatPattern == 'weekly') {
                          _selectedDays = <int>{weekday};
                          return;
                        }
                        if (_selectedDays.contains(weekday)) {
                          if (_selectedDays.length == 1) {
                            return;
                          }
                          _selectedDays.remove(weekday);
                        } else {
                          _selectedDays.add(weekday);
                        }
                      }),
                    ),
                ],
              ),
            ],
          ];
          final rightColumn = <Widget>[
            Text(
              localizedText(
                context,
                en: 'Routine time',
                ar: 'وقت الروتين',
                de: 'Routinezeit',
                ru: 'Время рутины',
              ),
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.mutedTextColor(context, opacity: 0.74),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PatternChip(
                  label: localizedText(
                    context,
                    en: 'None',
                    ar: 'بدون',
                    de: 'Keine',
                    ru: 'Нет',
                  ),
                  active: _scheduledMinutes == null,
                  onTap: () => setState(() => _scheduledMinutes = null),
                ),
                _PatternChip(
                  label: _scheduledMinutes == null
                      ? localizedText(
                          context,
                          en: 'Set time',
                          ar: 'تحديد الوقت',
                          de: 'Zeit festlegen',
                          ru: 'Указать время',
                        )
                      : _formatMinutesLabel(_scheduledMinutes!),
                  active: _scheduledMinutes != null,
                  onTap: () => _pickScheduledTime(context),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              localizedText(
                context,
                en: 'Reminder',
                ar: 'تذكير',
                de: 'Erinnerung',
                ru: 'Напоминание',
              ),
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.mutedTextColor(context, opacity: 0.74),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PatternChip(
                  label: localizedText(
                    context,
                    en: 'None',
                    ar: 'بدون',
                    de: 'Keine',
                    ru: 'Нет',
                  ),
                  active: _reminderMinutes == null,
                  onTap: () => setState(() => _reminderMinutes = null),
                ),
                _PatternChip(
                  label: _reminderMinutes == null
                      ? localizedText(
                          context,
                          en: 'Set time',
                          ar: 'تحديد الوقت',
                          de: 'Zeit festlegen',
                          ru: 'Указать время',
                        )
                      : _formatMinutesLabel(_reminderMinutes!),
                  active: _reminderMinutes != null,
                  onTap: () => _pickReminderTime(context),
                ),
              ],
            ),
          ];

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...introFields,
                if (useWideLayout) ...[
                  const Divider(),
                  const SizedBox(height: 18),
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
                  const SizedBox(height: 18),
                  ...rightColumn,
                ],
                const SizedBox(height: 26),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        l10n.commonCancel,
                        style: TextStyle(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.black,
                      ),
                      child: Text(
                        l10n.commonSave,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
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

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      return;
    }

    final details = _detailsController.text.trim();
    final repeatDaysCsv = switch (_repeatPattern) {
      'weekly' => encodeRoutineRepeatDaysCsv(
          <int>{
            (_selectedDays.toList()..sort()).isEmpty
                ? DateTime.now().weekday
                : (_selectedDays.toList()..sort()).first,
          },
        ),
      'selected_days' => encodeRoutineRepeatDaysCsv(_selectedDays),
      _ => null,
    };

    final repo = ref.read(routinesRepositoryProvider);
    if (_isEditing) {
      await repo.updateRoutine(
        routineId: widget.routine!.id,
        title: title,
        details: details.isEmpty ? null : details,
        repeatPattern: _repeatPattern,
        repeatDaysCsv: repeatDaysCsv,
        scheduledMinutes: _scheduledMinutes,
        reminderMinutes: _reminderMinutes,
      );
    } else {
      await repo.addRoutine(
        sourceNoteId: widget.routine?.sourceNoteId,
        title: title,
        details: details.isEmpty ? null : details,
        repeatPattern: _repeatPattern,
        repeatDaysCsv: repeatDaysCsv,
        scheduledMinutes: _scheduledMinutes,
        reminderMinutes: _reminderMinutes,
      );
    }

    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _pickReminderTime(BuildContext dialogContext) async {
    final initialMinutes = _reminderMinutes ?? (8 * 60);
    final picked = await showTimePicker(
      context: dialogContext,
      initialTime: TimeOfDay(
        hour: initialMinutes ~/ 60,
        minute: initialMinutes % 60,
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _reminderMinutes = (picked.hour * 60) + picked.minute;
    });
  }

  Future<void> _pickScheduledTime(BuildContext dialogContext) async {
    final initialMinutes = _scheduledMinutes ?? (9 * 60);
    final picked = await showTimePicker(
      context: dialogContext,
      initialTime: TimeOfDay(
        hour: initialMinutes ~/ 60,
        minute: initialMinutes % 60,
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _scheduledMinutes = (picked.hour * 60) + picked.minute;
    });
  }

  String _formatMinutesLabel(int minutes) {
    final now = DateTime.now();
    final value = DateTime(
      now.year,
      now.month,
      now.day,
      minutes ~/ 60,
      minutes % 60,
    );
    return TimeOfDay.fromDateTime(value).format(context);
  }
}

class _PatternChip extends StatelessWidget {
  const _PatternChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: active
              ? AppTheme.primary.withValues(alpha: 0.14)
              : Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: active
                ? AppTheme.primary.withValues(alpha: 0.34)
                : Theme.of(context).colorScheme.outline.withValues(alpha: 0.16),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active
                ? AppTheme.primary
                : Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
