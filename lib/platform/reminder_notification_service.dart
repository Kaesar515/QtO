import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mind_flow/database/app_database.dart';
import 'package:mind_flow/database/routines_repository.dart';
import 'package:mind_flow/database/tasks_repository.dart';
import 'package:mind_flow/domain/routine_schedule.dart';

final reminderNotificationServiceProvider =
    Provider<ReminderNotificationService>((ref) {
  final service = ReminderNotificationService(
    tasksRepository: ref.watch(tasksRepositoryProvider),
    routinesRepository: ref.watch(routinesRepositoryProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

class ReminderTapPayload {
  const ReminderTapPayload({
    required this.routeType,
    required this.entityId,
  });

  final String routeType;
  final int entityId;

  static ReminderTapPayload? fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return null;
    }
    final routeType = map['routeType'];
    final entityId = map['entityId'];
    if (routeType is! String || entityId is! int) {
      return null;
    }
    return ReminderTapPayload(
      routeType: routeType,
      entityId: entityId,
    );
  }
}

class ReminderScheduleEntry {
  const ReminderScheduleEntry({
    required this.id,
    required this.routeType,
    required this.entityId,
    required this.title,
    required this.body,
    required this.mode,
    this.scheduledAtMillis,
    this.hour,
    this.minute,
    this.weekday,
  });

  final String id;
  final String routeType;
  final int entityId;
  final String title;
  final String body;
  final String mode;
  final int? scheduledAtMillis;
  final int? hour;
  final int? minute;
  final int? weekday;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'routeType': routeType,
      'entityId': entityId,
      'title': title,
      'body': body,
      'mode': mode,
      'scheduledAtMillis': scheduledAtMillis,
      'hour': hour,
      'minute': minute,
      'weekday': weekday,
    };
  }
}

class ReminderNotificationService {
  ReminderNotificationService({
    required TasksRepository tasksRepository,
    required RoutinesRepository routinesRepository,
  })  : _tasksRepository = tasksRepository,
        _routinesRepository = routinesRepository;

  static const MethodChannel _channel =
      MethodChannel('mindflow/reminder_notifications');
  static const _taskRouteType = 'task';
  static const _routineRouteType = 'routine';

  final TasksRepository _tasksRepository;
  final RoutinesRepository _routinesRepository;
  final StreamController<ReminderTapPayload> _tapController =
      StreamController<ReminderTapPayload>.broadcast();

  StreamSubscription<List<Task>>? _tasksSubscription;
  StreamSubscription<List<RoutineItem>>? _routinesSubscription;
  Timer? _scheduleDebounce;
  List<Task> _latestTasks = const <Task>[];
  List<RoutineItem> _latestRoutines = const <RoutineItem>[];
  bool _isInitialized = false;
  bool _hasRequestedPermission = false;

  Stream<ReminderTapPayload> get tapStream => _tapController.stream;

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }
    _isInitialized = true;

    if (!_supportsPlatform) {
      return;
    }

    _channel.setMethodCallHandler(_handleMethodCall);
    try {
      await _channel.invokeMethod<void>('initializeReminders');
      final initialPayload = ReminderTapPayload.fromMap(
        await _channel.invokeMapMethod<dynamic, dynamic>(
          'consumeInitialReminderPayload',
        ),
      );
      if (initialPayload != null) {
        scheduleMicrotask(() => _tapController.add(initialPayload));
      }
    } on PlatformException {
      // Reminder notifications are best-effort; task and routine data remains
      // available inside the app even if native scheduling fails.
    }

    _tasksSubscription = _tasksRepository.watchAllTasks().listen((tasks) {
      _latestTasks = tasks;
      _scheduleSync();
    });
    _routinesSubscription =
        _routinesRepository.watchAllActiveRoutines().listen((routines) {
      _latestRoutines = routines;
      _scheduleSync();
    });
  }

  Future<void> dispose() async {
    _scheduleDebounce?.cancel();
    await _tasksSubscription?.cancel();
    await _routinesSubscription?.cancel();
    await _tapController.close();
  }

  static List<ReminderScheduleEntry> buildSchedules({
    required List<Task> tasks,
    required List<RoutineItem> routines,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final schedules = <ReminderScheduleEntry>[];

    for (final task in tasks) {
      if (task.archivedAt != null || task.status == 'completed') {
        continue;
      }
      final reminderAt = task.reminderAt;
      if (reminderAt == null || !reminderAt.isAfter(referenceNow)) {
        continue;
      }
      schedules.add(
        ReminderScheduleEntry(
          id: 'task_${task.id}',
          routeType: _taskRouteType,
          entityId: task.id,
          title: task.title.trim().isEmpty ? 'Task reminder' : task.title.trim(),
          body: _taskReminderBody(task),
          mode: 'one_shot',
          scheduledAtMillis: reminderAt.millisecondsSinceEpoch,
        ),
      );
    }

    for (final routine in routines) {
      if (routine.archived) {
        continue;
      }
      final reminderMinutes = routine.reminderMinutes;
      if (reminderMinutes == null ||
          reminderMinutes < 0 ||
          reminderMinutes > (24 * 60) - 1) {
        continue;
      }
      final hour = reminderMinutes ~/ 60;
      final minute = reminderMinutes % 60;
      final scheduledWeekdays = routineScheduledWeekdays(routine).toList()
        ..sort();

      switch (normalizeRoutineRepeatPattern(routine.repeatPattern)) {
        case 'daily':
          schedules.add(
            ReminderScheduleEntry(
              id: 'routine_${routine.id}_daily',
              routeType: _routineRouteType,
              entityId: routine.id,
              title:
                  routine.title.trim().isEmpty ? 'Routine reminder' : routine.title.trim(),
              body: _routineReminderBody(routine),
              mode: 'daily',
              hour: hour,
              minute: minute,
            ),
          );
          break;
        case 'weekdays':
          for (final weekday in const <int>[1, 2, 3, 4, 5]) {
            schedules.add(
              ReminderScheduleEntry(
                id: 'routine_${routine.id}_weekday_$weekday',
                routeType: _routineRouteType,
                entityId: routine.id,
                title: routine.title.trim().isEmpty
                    ? 'Routine reminder'
                    : routine.title.trim(),
                body: _routineReminderBody(routine),
                mode: 'weekly',
                hour: hour,
                minute: minute,
                weekday: weekday,
              ),
            );
          }
          break;
        case 'weekly':
        case 'selected_days':
          for (final weekday in scheduledWeekdays) {
            schedules.add(
              ReminderScheduleEntry(
                id: 'routine_${routine.id}_weekday_$weekday',
                routeType: _routineRouteType,
                entityId: routine.id,
                title: routine.title.trim().isEmpty
                    ? 'Routine reminder'
                    : routine.title.trim(),
                body: _routineReminderBody(routine),
                mode: 'weekly',
                hour: hour,
                minute: minute,
                weekday: weekday,
              ),
            );
          }
          break;
        default:
          break;
      }
    }

    return schedules;
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onReminderTapped') {
      return;
    }
    final payload = ReminderTapPayload.fromMap(call.arguments as Map?);
    if (payload != null && !_tapController.isClosed) {
      _tapController.add(payload);
    }
  }

  void _scheduleSync() {
    if (!_supportsPlatform) {
      return;
    }
    _scheduleDebounce?.cancel();
    _scheduleDebounce = Timer(
      const Duration(milliseconds: 250),
      () => unawaited(_pushSchedules()),
    );
  }

  Future<void> _pushSchedules() async {
    final schedules = buildSchedules(
      tasks: _latestTasks,
      routines: _latestRoutines,
    );

    if (schedules.isNotEmpty && !_hasRequestedPermission) {
      _hasRequestedPermission = true;
      try {
        await _channel.invokeMethod<bool>('requestPermissionIfNeeded');
      } on PlatformException {
        // Keep going so native platforms can still store schedules where
        // allowed even if the permission prompt fails.
      }
    }

    try {
      await _channel.invokeMethod<void>(
        'replaceReminderSchedules',
        {
          'reminders': schedules.map((item) => item.toMap()).toList(),
        },
      );
    } on PlatformException {
      // Native scheduling is best-effort.
    }
  }

  static String _taskReminderBody(Task task) {
    final details = task.details?.trim();
    if (details != null && details.isNotEmpty) {
      return details;
    }
    return 'Task reminder';
  }

  static String _routineReminderBody(RoutineItem routine) {
    final details = routine.details?.trim();
    if (details != null && details.isNotEmpty) {
      return details;
    }
    return 'Routine reminder';
  }

  bool get _supportsPlatform => Platform.isAndroid || Platform.isIOS;
}
