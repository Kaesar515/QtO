import 'package:mind_flow/domain/calendar_date.dart';
import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

class TaskCalendarDialog extends StatefulWidget {
  const TaskCalendarDialog({
    super.key,
    required this.initialDate,
    required this.taskDayKeys,
  });

  final DateTime initialDate;
  final Set<String> taskDayKeys;

  @override
  State<TaskCalendarDialog> createState() => _TaskCalendarDialogState();
}

class _TaskCalendarDialogState extends State<TaskCalendarDialog> {
  late DateTime _focusedMonth;

  @override
  void initState() {
    super.initState();
    _focusedMonth =
        DateTime(widget.initialDate.year, widget.initialDate.month);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visibleDays = _visibleDaysForMonth(_focusedMonth);

    return Dialog(
      backgroundColor: AppTheme.panelSurfaceColor(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => setState(() {
                    _focusedMonth =
                        DateTime(_focusedMonth.year, _focusedMonth.month - 1);
                  }),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    _monthLabel(_focusedMonth),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() {
                    _focusedMonth =
                        DateTime(_focusedMonth.year, _focusedMonth.month + 1);
                  }),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Row(
              children: [
                _WeekdayLabel('Mon'),
                _WeekdayLabel('Tue'),
                _WeekdayLabel('Wed'),
                _WeekdayLabel('Thu'),
                _WeekdayLabel('Fri'),
                _WeekdayLabel('Sat'),
                _WeekdayLabel('Sun'),
              ],
            ),
            const SizedBox(height: 8),
            for (var week = 0; week < 6; week++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    for (var day = 0; day < 7; day++)
                      _buildDayCell(
                        context,
                        visibleDays[(week * 7) + day],
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    final today = _normalize(DateTime.now());
                    Navigator.of(context).pop(today);
                  },
                  child: const Text('Today'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayCell(BuildContext context, DateTime day) {
    final normalizedDay = _normalize(day);
    final today = _normalize(DateTime.now());
    final isCurrentMonth = day.month == _focusedMonth.month;
    final isSelected = normalizedDay == _normalize(widget.initialDate);
    final hasTask = widget.taskDayKeys.contains(_dayKey(day));
    const accent = AppTheme.primary;
    final textColor = isCurrentMonth
        ? Theme.of(context).colorScheme.onSurface
        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.28);

    return Expanded(
      child: AspectRatio(
        aspectRatio: 0.88,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: InkWell(
            key: ValueKey('task-calendar-day-${_dayKey(day)}'),
            borderRadius: BorderRadius.circular(16),
            onTap: isCurrentMonth
                ? () => Navigator.of(context).pop(normalizedDay)
                : null,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: isSelected
                    ? accent.withValues(alpha: 0.18)
                    : today == normalizedDay
                        ? accent.withValues(alpha: 0.08)
                        : Colors.transparent,
                border: Border.all(
                  color: isSelected
                      ? accent.withValues(alpha: 0.42)
                      : today == normalizedDay
                          ? accent.withValues(alpha: 0.18)
                          : Colors.transparent,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${day.day}',
                    style: TextStyle(
                      fontWeight: isSelected || today == normalizedDay
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected ? accent : textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 8,
                    child: Center(
                      child: hasTask
                          ? Container(
                              key: ValueKey('task-calendar-dot-${_dayKey(day)}'),
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<DateTime> _visibleDaysForMonth(DateTime month) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final lastOfMonth = DateTime(month.year, month.month + 1, 0);
    final startOffset = firstOfMonth.weekday - 1;
    final start = firstOfMonth.shiftCalendarDays(-(startOffset));
    final endOffset = 7 - lastOfMonth.weekday;
    final end = lastOfMonth.shiftCalendarDays(endOffset == 7 ? 0 : endOffset);
    final visible = <DateTime>[];
    var current = start;
    while (!current.isAfter(end) || visible.length < 42) {
      visible.add(current);
      current = current.shiftCalendarDays(1);
      if (visible.length == 42) {
        break;
      }
    }
    return visible;
  }

  DateTime _normalize(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  String _dayKey(DateTime date) {
    final normalized = _normalize(date);
    return '${normalized.year.toString().padLeft(4, '0')}-${normalized.month.toString().padLeft(2, '0')}-${normalized.day.toString().padLeft(2, '0')}';
  }

  String _monthLabel(DateTime month) {
    const months = <String>[
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[month.month - 1]} ${month.year}';
  }
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.54),
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}
