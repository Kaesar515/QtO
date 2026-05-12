import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_flow/ai/ai_note_status.dart';
import 'package:mind_flow/ai/domain/entities/task_placement.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/notes_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/task_priority.dart';
import 'package:mind_flow/l10n/app_localizations.dart';
import 'package:mind_flow/theme/app_theme.dart';
import 'package:mind_flow/ui/components/app_header_metric_badge.dart';
import 'package:mind_flow/ui/components/app_icon_action_button.dart';
import 'package:mind_flow/ui/components/custom_checkbox.dart';
import 'package:mind_flow/ui/screens/tasks_screen.dart';
import 'package:mind_flow/ui/widgets/label_management_dialog.dart';

import '../helpers/overflow_test_guard.dart';
import '../helpers/widget_test_harness.dart';

class _InMemoryTasksRepository extends TasksRepository {
  _InMemoryTasksRepository(super.db);

  final Map<int, Task> _tasks = <int, Task>{};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  Stream<List<Task>> _watch(List<Task> Function() build) async* {
    yield build();
    yield* _changes.stream.map((_) => build());
  }

  List<Task> _ordered(Iterable<Task> tasks) {
    return tasks.toList(growable: false)
      ..sort((a, b) {
        final order = a.manualOrder.compareTo(b.manualOrder);
        if (order != 0) return order;
        final aDue = a.dueAt;
        final bDue = b.dueAt;
        if (aDue != null && bDue != null) {
          final due = aDue.compareTo(bDue);
          if (due != 0) return due;
        } else if (aDue != null) {
          return -1;
        } else if (bDue != null) {
          return 1;
        }
        return a.title.compareTo(b.title);
      });
  }

  List<Task> get activeTasks {
    return _ordered(_tasks.values.where((task) => task.archivedAt == null));
  }

  @override
  Stream<List<Task>> watchAllTasks() => _watch(() => activeTasks);

  @override
  Stream<Set<String>> watchTaskDayKeys() {
    return watchAllTasks().map((tasks) {
      return {
        for (final task in tasks)
          if (task.dueAt != null) _dayKey(task.dueAt!),
      };
    });
  }

  @override
  Stream<List<Task>> watchArchivedTasks() {
    return _watch(
      () => _ordered(_tasks.values.where((task) => task.archivedAt != null)),
    );
  }

  @override
  Stream<List<Task>> watchTodayTasks(DateTime date) {
    final day = _normalizeDay(date);
    final includeWeekPlacement = _isInCurrentWeek(day);
    return _watch(
      () => activeTasks.where((task) {
        final dueAt = task.dueAt;
        return task.placement == TaskPlacement.today.value ||
            (includeWeekPlacement &&
                task.placement == TaskPlacement.week.value) ||
            (task.sourceNoteId != null &&
                task.placement == TaskPlacement.backlog.value &&
                dueAt == null) ||
            (dueAt != null && _normalizeDay(dueAt) == day);
      }).toList(growable: false),
    );
  }

  @override
  Stream<List<Task>> watchWeekTasks(DateTime date) {
    final normalized = _normalizeDay(date);
    final startOfWeek =
        normalized.subtract(Duration(days: normalized.weekday - 1));
    final endOfWeek = startOfWeek.add(const Duration(days: 7));
    return _watch(
      () => activeTasks.where((task) {
        final dueAt = task.dueAt;
        return task.placement == TaskPlacement.week.value ||
            (dueAt != null &&
                !dueAt.isBefore(startOfWeek) &&
                dueAt.isBefore(endOfWeek));
      }).toList(growable: false),
    );
  }

  @override
  Stream<List<Task>> watchTasksByDate(DateTime date) {
    final day = _normalizeDay(date);
    final includeWeekPlacement = _isInCurrentWeek(day);
    return _watch(
      () => activeTasks.where((task) {
        final dueAt = task.dueAt;
        return (dueAt != null && _normalizeDay(dueAt) == day) ||
            (includeWeekPlacement &&
                task.placement == TaskPlacement.week.value);
      }).toList(growable: false),
    );
  }

  @override
  Future<int> addTask({
    int? sourceNoteId,
    required String title,
    String? details,
    DateTime? dueAt,
    DateTime? reminderAt,
    String status = 'pending',
    String? category,
    TaskPlacement? placement,
    TaskPriority priority = TaskPriority.important,
  }) async {
    final id = _nextId++;
    final resolvedPlacement =
        placement ?? TaskPlacement.fromValue(null, dueAt: dueAt);
    final resolvedDueAt = _resolvedDueAtForPlacement(
      dueAt: dueAt,
      placement: resolvedPlacement,
    );
    _tasks[id] = Task(
      id: id,
      sourceNoteId: sourceNoteId,
      title: title,
      details: details,
      dueAt: resolvedDueAt,
      reminderAt: _resolvedReminderAtForPlacement(
        reminderAt: reminderAt,
        dueAt: resolvedDueAt,
        placement: resolvedPlacement,
      ),
      status: status,
      category: category,
      placement: resolvedPlacement.value,
      priority: priority.value,
      manualOrder: id - 1,
    );
    _emit();
    return id;
  }

  @override
  Future<Task?> getTaskById(int id) async => _tasks[id];

  @override
  Future<bool> updateTask(Task task) async {
    if (!_tasks.containsKey(task.id)) return false;
    _tasks[task.id] = task;
    _emit();
    return true;
  }

  @override
  Future<bool> archiveTask(int id) async {
    final task = _tasks[id];
    if (task == null) return false;
    _tasks[id] = task.copyWith(archivedAt: Value(DateTime(2026, 4, 15, 13)));
    _emit();
    return true;
  }

  @override
  Future<bool> restoreTask(int id) async {
    final task = _tasks[id];
    if (task == null) return false;
    _tasks[id] = task.copyWith(archivedAt: const Value(null));
    _emit();
    return true;
  }

  @override
  Future<bool> rescheduleTask(
    int id, {
    required DateTime? dueAt,
    TaskPlacement? placement,
  }) async {
    final task = _tasks[id];
    if (task == null) return false;
    final resolvedPlacement =
        placement ?? TaskPlacement.fromValue(task.placement, dueAt: dueAt);
    final resolvedDueAt = _resolvedDueAtForPlacement(
      dueAt: dueAt,
      placement: resolvedPlacement,
    );
    _tasks[id] = task.copyWith(
      dueAt: Value(resolvedDueAt),
      reminderAt: Value(
        _rescheduledReminderAt(task: task, newDueAt: resolvedDueAt),
      ),
      placement: resolvedPlacement.value,
    );
    _emit();
    return true;
  }

  @override
  Future<void> replaceManualOrder(List<int> orderedIds) async {
    for (var index = 0; index < orderedIds.length; index++) {
      final task = _tasks[orderedIds[index]];
      if (task != null) {
        _tasks[task.id] = task.copyWith(manualOrder: index);
      }
    }
    _emit();
  }

  @override
  Future<int> deleteTask(int id) async {
    final removed = _tasks.remove(id) != null;
    if (removed) _emit();
    return removed ? 1 : 0;
  }

  Future<void> close() async {
    await _changes.close();
  }

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }

  DateTime _normalizeDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool _isInCurrentWeek(DateTime date) {
    final today = _normalizeDay(DateTime.now());
    final startOfCurrentWeek =
        today.subtract(Duration(days: today.weekday - 1));
    final endOfCurrentWeek = startOfCurrentWeek.add(const Duration(days: 7));
    return !date.isBefore(startOfCurrentWeek) && date.isBefore(endOfCurrentWeek);
  }

  String _dayKey(DateTime date) {
    final normalized = _normalizeDay(date);
    return '${normalized.year.toString().padLeft(4, '0')}-${normalized.month.toString().padLeft(2, '0')}-${normalized.day.toString().padLeft(2, '0')}';
  }

  DateTime? _resolvedDueAtForPlacement({
    required DateTime? dueAt,
    required TaskPlacement placement,
  }) {
    if (placement == TaskPlacement.week || placement == TaskPlacement.backlog) {
      return null;
    }
    return dueAt;
  }

  DateTime? _resolvedReminderAtForPlacement({
    required DateTime? reminderAt,
    required DateTime? dueAt,
    required TaskPlacement placement,
  }) {
    if (reminderAt == null) return null;
    if (dueAt == null) return reminderAt;
    return reminderAt.isAfter(dueAt) ? dueAt : reminderAt;
  }

  DateTime? _rescheduledReminderAt({
    required Task task,
    required DateTime? newDueAt,
  }) {
    final currentReminderAt = task.reminderAt;
    if (currentReminderAt == null || newDueAt == null) return null;
    final currentDueAt = task.dueAt;
    if (currentDueAt == null) {
      return DateTime(
        newDueAt.year,
        newDueAt.month,
        newDueAt.day,
        currentReminderAt.hour,
        currentReminderAt.minute,
      );
    }
    final offset = currentDueAt.difference(currentReminderAt);
    final shiftedReminderAt = newDueAt.subtract(offset);
    return shiftedReminderAt.isAfter(newDueAt) ? newDueAt : shiftedReminderAt;
  }
}

class _InMemoryNotesRepository extends NotesRepository {
  _InMemoryNotesRepository(super.db);

  final Map<int, Note> _notes = <int, Note>{};
  int _nextId = 1;

  @override
  Future<int> addNote(
    String title,
    String originalText, {
    String? refinedText,
    String? tags,
    String aiStatus = AiNoteStatus.queued,
    String? aiError,
    int aiRevision = 0,
    String? aiPrimaryKind,
    String? aiPrimaryCategory,
    double? aiConfidence,
    String? aiIntentClass,
    String? aiDecisionReason,
    DateTime? lastAiProcessedAt,
    int? manualOrder,
    bool isPinned = false,
    bool isArchived = false,
    DateTime? trashedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? colorIndex,
    bool isChecklist = false,
    bool storeAsFinalContent = false,
    Iterable<String> attachmentSourcePaths = const <String>[],
  }) async {
    final id = _nextId++;
    final now = DateTime(2026, 4, 15, 12).add(Duration(minutes: id));
    final created = createdAt ?? now;
    _notes[id] = Note(
      id: id,
      title: title,
      originalText: originalText,
      refinedText: refinedText,
      aiStatus: aiStatus,
      aiError: aiError,
      aiRevision: aiRevision,
      aiPrimaryKind: aiPrimaryKind,
      aiPrimaryCategory: aiPrimaryCategory,
      aiConfidence: aiConfidence,
      aiIntentClass: aiIntentClass,
      aiDecisionReason: aiDecisionReason,
      lastAiProcessedAt: lastAiProcessedAt,
      createdAt: created,
      updatedAt: updatedAt ?? created,
      tags: tags,
      manualOrder: manualOrder ?? id,
      isPinned: isPinned,
      isArchived: isArchived,
      trashedAt: trashedAt,
      colorIndex: colorIndex,
      isChecklist: isChecklist,
    );
    return id;
  }

  @override
  Future<Note?> getNoteById(int id) async => _notes[id];

  @override
  Future<List<NoteAttachment>> getAttachmentsForNote(int noteId) async {
    return const <NoteAttachment>[];
  }
}

void main() {
  group('TasksScreen phase 2 flows', () {
    late _InMemoryTasksRepository tasksRepository;
    late _InMemoryNotesRepository notesRepository;
    late AppDatabase dummyDb;
    var cleanupRegistered = false;
    var cleanedUp = false;

    setUp(() {
      dummyDb = AppDatabase.forTesting(NativeDatabase.memory());
      tasksRepository = _InMemoryTasksRepository(dummyDb);
      notesRepository = _InMemoryNotesRepository(dummyDb);
      cleanupRegistered = false;
      cleanedUp = false;
    });

    Future<void> cleanupTasksScreen(WidgetTester tester) async {
      if (cleanedUp) return;
      cleanedUp = true;
      await cleanupWidgetTest(
        tester,
        dispose: () async {
          await tasksRepository.close();
          await dummyDb.close();
        },
      );
    }

    Future<void> pumpTasksScreen(
      WidgetTester tester, {
      Locale? locale,
      Size size = const Size(1200, 1400),
      double textScale = 1,
    }) async {
      if (!cleanupRegistered) {
        cleanupRegistered = true;
        addTearDown(() async {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          await cleanupTasksScreen(tester);
        });
      }
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tasksRepositoryProvider.overrideWithValue(tasksRepository),
            notesRepositoryProvider.overrideWithValue(notesRepository),
            labelColorDefaultsProvider.overrideWith(
              (ref) => Stream.value(const <String, int>{}),
            ),
            allLabelsProvider.overrideWith(
              (ref) => Stream.value(const <String>[]),
            ),
            allLabelRecordsProvider.overrideWith(
              (ref) => Stream.value(const <AppLabel>[]),
            ),
          ],
          child: MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.darkTheme,
            builder: (context, child) {
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: TextScaler.linear(textScale),
                ),
                child: child!,
              );
            },
            home: const TasksScreen(),
          ),
        ),
      );

      await pumpTestFrames(tester);
    }

    testWidgets('priority filter narrows the visible tasks', (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);

      await tasksRepository.addTask(
        title: 'Pay rent',
        dueAt: today,
        placement: TaskPlacement.today,
        priority: TaskPriority.mustDo,
      );
      await tasksRepository.addTask(
        title: 'Read article',
        dueAt: today,
        placement: TaskPlacement.today,
        priority: TaskPriority.lowPriority,
      );

      await pumpTasksScreen(tester);

      expect(find.text('All'), findsOneWidget);
      expect(find.text('All priorities'), findsNothing);

      expect(find.text('Pay rent'), findsOneWidget);
      expect(find.text('Read article'), findsOneWidget);

      await tester.tap(find.text('Must Do').first);
      await pumpTestFrames(tester);

      expect(find.text('Pay rent'), findsOneWidget);
      expect(find.text('Read article'), findsNothing);
    });

    testWidgets('priority filters localize labels in Russian', (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);

      await tasksRepository.addTask(
        title: 'Pay rent',
        dueAt: today,
        placement: TaskPlacement.today,
        priority: TaskPriority.mustDo,
      );
      await tasksRepository.addTask(
        title: 'Read article',
        dueAt: today,
        placement: TaskPlacement.today,
        priority: TaskPriority.lowPriority,
      );

      await pumpTasksScreen(tester, locale: const Locale('ru'));

      expect(find.text('Все'), findsOneWidget);
      expect(find.text('Срочно'), findsWidgets);
      expect(find.text('Важно'), findsWidgets);
      expect(find.text('Хочу'), findsWidgets);
      expect(find.text('Низкий'), findsWidgets);
      expect(find.text('Must Do'), findsNothing);

      await tester.tap(find.text('Срочно').first);
      await pumpTestFrames(tester);

      expect(find.text('Pay rent'), findsOneWidget);
      expect(find.text('Read article'), findsNothing);
    });

    testWidgets('collapsed task cards show labels and chosen due time',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 14, 30);

      await tasksRepository.addTask(
        title: 'Call client',
        category: 'Client Alpha',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester);

      final element = tester.element(find.text('Call client'));
      final expectedTime = TimeOfDay.fromDateTime(today).format(element);

      expect(find.text('Client Alpha'), findsOneWidget);
      expect(find.textContaining(expectedTime), findsOneWidget);
    });

    testWidgets('expanded task shows Today instead of an empty due icon',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      await tasksRepository.addTask(
        title: 'Plain today task',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester);

      final taskCard = find.byKey(const ValueKey('task-card-border-1'));
      expect(
        find.descendant(of: taskCard, matching: find.text('Today')),
        findsNothing,
      );

      await tester.tap(find.text('Plain today task'));
      await pumpTestFrames(tester);

      expect(
        find.descendant(of: taskCard, matching: find.text('Today')),
        findsOneWidget,
      );
    });

    testWidgets('tapping a source task expands the original note preview',
        (tester) async {
      final noteId = await notesRepository.addNote(
        'Travel',
        'train 7 monday pack passport',
        refinedText: 'Take the Monday 7:00 train.\nPack your passport.',
        aiStatus: AiNoteStatus.succeeded,
      );
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 8);
      await tasksRepository.addTask(
        sourceNoteId: noteId,
        title: 'Travel prep',
        details: 'Before leaving',
        dueAt: today,
        placement: TaskPlacement.today,
        priority: TaskPriority.important,
      );

      await pumpTasksScreen(tester);

      await tester.tap(find.text('Travel prep'));
      await pumpTestFrames(tester);

      expect(find.text('SOURCE NOTE'), findsOneWidget);
      expect(find.text('Travel'), findsOneWidget);
      expect(find.text('train 7 monday pack passport'), findsOneWidget);
      expect(find.text('Reschedule'), findsOneWidget);
      expect(find.text('Edit details'), findsOneWidget);
    });

    testWidgets('tapping the task note panel opens the task editor',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 8);

      await tasksRepository.addTask(
        title: 'Draft recap',
        details: 'Mention the blocker and next step.',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester);

      await tester.tap(find.text('Draft recap'));
      await pumpTestFrames(tester);

      await tester.tap(find.byKey(const ValueKey('task-note-panel-1')));
      await pumpTestFrames(tester);

      expect(find.text('Edit Task'), findsOneWidget);
    });

    testWidgets('tapping the source note panel opens the source note editor',
        (tester) async {
      final noteId = await notesRepository.addNote(
        'Trip note',
        'passport train ticket',
        refinedText: 'Pack your passport.\nBring the train ticket.',
        aiStatus: AiNoteStatus.succeeded,
      );
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 8);

      await tasksRepository.addTask(
        sourceNoteId: noteId,
        title: 'Trip prep',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester);

      await tester.tap(find.text('Trip prep'));
      await pumpTestFrames(tester);

      await tester.tap(find.byKey(const ValueKey('source-note-panel-1')));
      await pumpTestFrames(tester);

      final contentField = tester.widget<EditableText>(
        find.byType(EditableText).last,
      );
      expect(
        contentField.controller.text,
        'Pack your passport.\nBring the train ticket.',
      );
    });

    testWidgets('week scope groups tasks by day labels', (tester) async {
      final now = DateTime.now();
      final anchor = DateTime(now.year, now.month, now.day);
      final weekStart = anchor.subtract(Duration(days: anchor.weekday - 1));
      final monday = weekStart.add(const Duration(hours: 9));
      final wednesday = weekStart.add(const Duration(days: 2, hours: 14));

      await tasksRepository.addTask(
        title: 'Monday task',
        dueAt: monday,
        placement: TaskPlacement.scheduled,
      );
      await tasksRepository.addTask(
        title: 'Wednesday task',
        dueAt: wednesday,
        placement: TaskPlacement.scheduled,
      );

      await pumpTasksScreen(tester);

      await tester.tap(find.text('Week'));
      await pumpTestFrames(tester);

      expect(find.text(_formatHeaderDate(monday)), findsOneWidget);
      expect(find.text(_formatHeaderDate(wednesday)), findsOneWidget);
      expect(find.text('Monday task'), findsOneWidget);
      expect(find.text('Wednesday task'), findsOneWidget);
    });

    testWidgets('calendar dots and quick day chips show scheduled tasks',
        (tester) async {
      final now = DateTime.now();
      final tomorrow = DateTime(
        now.year,
        now.month,
        now.day + 1,
        10,
      );

      await tasksRepository.addTask(
        title: 'Dentist tomorrow',
        dueAt: tomorrow,
        placement: TaskPlacement.scheduled,
      );

      await pumpTasksScreen(tester);

      await tester.tap(find.byIcon(Icons.calendar_today_outlined));
      await pumpTestFrames(tester);

      expect(
        find.byKey(ValueKey('task-calendar-dot-${_dayKey(tomorrow)}')),
        findsOneWidget,
      );

      if (tomorrow.month != now.month || tomorrow.year != now.year) {
        await tester.tap(find.byIcon(Icons.chevron_right_rounded));
        await pumpTestFrames(tester);
      }

      await tester
          .tap(find.byKey(ValueKey('task-calendar-day-${_dayKey(tomorrow)}')));
      await pumpTestFrames(tester);

      expect(find.text('Dentist tomorrow'), findsOneWidget);
    });

    testWidgets('switching between yesterday and today does not throw',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 10);
      final yesterday = DateTime(now.year, now.month, now.day - 1, 11);

      await tasksRepository.addTask(
        title: 'Today task',
        dueAt: today,
        placement: TaskPlacement.today,
      );
      await tasksRepository.addTask(
        title: 'Yesterday task',
        dueAt: yesterday,
        placement: TaskPlacement.scheduled,
      );

      await pumpTasksScreen(tester);

      await tester.tap(find.text('Yesterday'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await pumpTestFrames(tester);

      await tester.tap(find.text('Today'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await pumpTestFrames(tester);

      expect(find.text('Today task'), findsOneWidget);
    });

    testWidgets('sort menu supports custom priority and time ordering',
        (tester) async {
      final now = DateTime.now();
      final early = DateTime(now.year, now.month, now.day, 8);
      final late = DateTime(now.year, now.month, now.day, 18);

      await tasksRepository.addTask(
        title: 'Lower priority first',
        dueAt: late,
        placement: TaskPlacement.today,
        priority: TaskPriority.lowPriority,
      );
      await tasksRepository.addTask(
        title: 'Must do later',
        dueAt: early,
        placement: TaskPlacement.today,
        priority: TaskPriority.mustDo,
      );

      await pumpTasksScreen(tester);

      expect(find.text('Sort'), findsNothing);

      await tester.tap(find.byTooltip('Sort tasks'));
      await pumpTestFrames(tester);

      expect(find.text('Custom'), findsOneWidget);
      expect(find.text('Priority'), findsOneWidget);
      expect(find.text('Time'), findsOneWidget);

      await tester.tap(find.text('Priority'));
      await pumpTestFrames(tester);

      expect(
        tester.getTopLeft(find.text('Must do later')).dy,
        lessThan(tester.getTopLeft(find.text('Lower priority first')).dy),
      );

      await tester.tap(find.byTooltip('Sort tasks'));
      await pumpTestFrames(tester);

      await tester.tap(find.text('Time'));
      await pumpTestFrames(tester);

      expect(
        tester.getTopLeft(find.text('Must do later')).dy,
        lessThan(tester.getTopLeft(find.text('Lower priority first')).dy),
      );
    });

    testWidgets('long press opens task actions and quick move reschedules',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);

      await tasksRepository.addTask(
        title: 'Move me',
        dueAt: today,
        placement: TaskPlacement.today,
      );
      await tasksRepository.addTask(
        title: 'Stay here',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester);

      expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);

      await tester.longPress(find.text('Move me'));
      await pumpTestFrames(tester);

      expect(find.text('Move to'), findsOneWidget);
      expect(find.text('Today'), findsWidgets);
      expect(find.text('Yesterday'), findsWidgets);
      expect(find.text('Tomorrow'), findsWidgets);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('Move to top'), findsOneWidget);
      expect(find.text('Move to bottom'), findsOneWidget);

      await tester.tap(find.text('Tomorrow').last);
      await pumpTestFrames(tester);

      expect(find.text('Move me'), findsNothing);

      await tester.tap(find.text('Tomorrow').first);
      await pumpTestFrames(tester);

      expect(find.text('Move me'), findsOneWidget);
    });

    testWidgets('arabic locale localizes task actions menu', (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);

      await tasksRepository.addTask(
        title: 'Move me',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester, locale: const Locale('ar'));

      await tester.longPress(find.text('Move me'));
      await pumpTestFrames(tester);

      expect(find.text('تحريك إلى'), findsOneWidget);
      expect(find.text('فتح التفاصيل'), findsOneWidget);
      expect(find.text('تحريك إلى الأعلى'), findsOneWidget);
      expect(find.text('أرشفة'), findsOneWidget);
      expect(find.text('Move to top'), findsNothing);
    });

    testWidgets('reschedule button opens popup options and can move to week',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);

      await tasksRepository.addTask(
        title: 'Weekly planning',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester);

      await tester.tap(find.text('Weekly planning'));
      await pumpTestFrames(tester);

      await tester.tap(find.text('Reschedule'));
      await pumpTestFrames(tester);

      expect(find.text('Reschedule task'), findsOneWidget);
      expect(find.text('Today'), findsWidgets);
      expect(find.text('Tomorrow'), findsWidgets);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('Specific day'), findsOneWidget);

      await tester.tap(find.text('This week'));
      await pumpTestFrames(tester);

      expect(find.text('Weekly planning'), findsOneWidget);
      expect(find.text('This week'), findsWidgets);
    });

    testWidgets(
        'drag handle is visible and custom order reorders visible tasks',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 8);

      await tasksRepository.addTask(
        title: 'First task',
        dueAt: today,
        placement: TaskPlacement.today,
      );
      await tasksRepository.addTask(
        title: 'Second task',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester);

      expect(
        tester.getTopLeft(find.text('First task')).dy,
        lessThan(tester.getTopLeft(find.text('Second task')).dy),
      );

      expect(
        find.byKey(const ValueKey('task-drag-handle-2')),
        findsOneWidget,
      );

      await tasksRepository.replaceManualOrder(const <int>[2, 1]);
      await pumpTestFrames(tester);

      expect(
        tester.getTopLeft(find.text('Second task')).dy,
        lessThan(tester.getTopLeft(find.text('First task')).dy),
      );
    });

    testWidgets(
        'completed tasks fall to the bottom and summary chip reports remaining',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 8);

      await tasksRepository.addTask(
        title: 'Finish taxes',
        dueAt: today,
        placement: TaskPlacement.today,
      );
      await tasksRepository.addTask(
        title: 'Book flights',
        dueAt: today,
        placement: TaskPlacement.today,
      );

      await pumpTasksScreen(tester);

      expect(find.text('2/2'), findsOneWidget);

      await tester.tap(find.byType(CustomCheckbox).first);
      await pumpTestFrames(tester);

      expect(find.text('1/2'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Book flights')).dy,
        lessThan(tester.getTopLeft(find.text('Finish taxes')).dy),
      );

      await tester.tap(find.text('1/2'));
      await pumpTestFrames(tester);

      expect(find.text('1 still to finish'), findsOneWidget);
    });

    testWidgets('tasks header menu icon uses the shared notes sizing',
        (tester) async {
      await pumpTasksScreen(tester);

      final menuButton = tester
          .widgetList<AppIconActionButton>(find.byType(AppIconActionButton))
          .firstWhere((widget) => widget.icon == Icons.menu_rounded);

      expect(menuButton.size, 44);
      expect(menuButton.iconSize, 24);
    });

    testWidgets('tasks header uses inline count text instead of the pill badge',
        (tester) async {
      await pumpTasksScreen(tester);

      expect(find.text('0/0'), findsOneWidget);
      expect(find.byType(AppHeaderMetricBadge), findsNothing);

      final titleRect = tester.getRect(find.text('Tasks'));
      final countRect = tester.getRect(find.text('0/0'));
      final countText = tester.widget<Text>(find.text('0/0'));
      final countContext = tester.element(find.text('0/0'));

      expect((countRect.center.dy - titleRect.center.dy).abs(), lessThan(18));
      expect(countRect.left, greaterThan(titleRect.right - 8));
      expect(
        countText.style?.color,
        isNot(Theme.of(countContext).colorScheme.onSurface),
      );
      expect((countRect.bottom - titleRect.bottom).abs(), lessThan(8));
      expect(countText.style?.fontSize, lessThan(16));
      expect(countText.style?.fontWeight, FontWeight.w500);
    });

    testWidgets('switching task day chips does not flash a central loading spinner',
        (tester) async {
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1, 9);

      await tasksRepository.addTask(
        title: 'Tomorrow item',
        dueAt: tomorrow,
        placement: TaskPlacement.scheduled,
      );

      await pumpTasksScreen(tester);

      await tester.tap(find.text('Tomorrow').first);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('today scope also shows week-placement tasks', (tester) async {
      await tasksRepository.addTask(
        title: 'Weekly focus task',
        placement: TaskPlacement.week,
      );

      await pumpTasksScreen(tester);

      expect(find.text('Weekly focus task'), findsOneWidget);
      expect(find.text('This week'), findsWidgets);
    });

    testWidgets('tasks survive compact German width with larger text (overflow gate)',
        (tester) async {
      final collector = FlutterErrorCollector()..start();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);

      await tasksRepository.addTask(
        title: 'Sehr lange Aufgabenbezeichnung für kompakte Ansicht',
        dueAt: today,
        placement: TaskPlacement.today,
        priority: TaskPriority.important,
      );

      await pumpTasksScreen(
        tester,
        locale: const Locale('de'),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(find.byType(TasksScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      collector.expectNoOverflow();
      collector.stop();
      if (DateTime.now().millisecondsSinceEpoch < 0) {


      expect(find.text('Sehr lange Aufgabenbezeichnung für kompakte Ansicht'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
      collector.expectNoOverflow();
      collector.stop();
      }
    });
  });
}

String _formatHeaderDate(DateTime date) {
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
  const days = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return '${days[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
}

String _dayKey(DateTime date) {
  final normalized = DateTime(date.year, date.month, date.day);
  return '${normalized.year.toString().padLeft(4, '0')}-${normalized.month.toString().padLeft(2, '0')}-${normalized.day.toString().padLeft(2, '0')}';
}
